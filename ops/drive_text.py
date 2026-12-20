"""Bounded Linux batch extractor for the private Drive inbox.

Ubuntu packages: poppler-utils antiword tesseract-ocr tesseract-ocr-fra
tesseract-ocr-eng. Standard library only. No office suite, URLs or macros.
"""
import os
from pathlib import Path
import re
import signal
import stat
import subprocess
import sys
import tempfile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
if not __package__:
    sys.path.insert(0, str(ROOT))
import document_extract as parser

LIMIT = 64 * parser.MIB
MAX_PAGES = 1200
MAX_TEXT = 5_000_000
TIMEOUT = 1200
MAGIC = {
    '.pdf': b'%PDF-', '.doc': bytes.fromhex('d0cf11e0a1b11ae1'),
    '.docx': b'PK\x03\x04', '.dotx': b'PK\x03\x04',
    '.png': b'\x89PNG\r\n\x1a\n', '.jpg': b'\xff\xd8\xff',
    '.jpeg': b'\xff\xd8\xff', '.webp': b'RIFF',
}
IMAGES = {'.jpg', '.jpeg', '.webp', '.png'}


def _check(suffix, data):
    if not data or suffix not in MAGIC or not data.startswith(MAGIC[suffix]):
        raise ValueError(parser.INVALID)
    if suffix == '.webp' and data[8:12] != b'WEBP':
        raise ValueError(parser.INVALID)


def _lang():
    languages = parser._tool('tesseract', '--list-langs').splitlines()
    for code in ('fra', 'eng'):
        if code in languages:
            return code
    raise parser._DocumentError('Données OCR absentes.')


def _pdf(source):
    info = parser._tool('pdfinfo', source)
    count = re.search(r'^Pages:\s*(\d+)\s*$', info, re.M)
    if not count or not 1 <= int(count[1]) <= MAX_PAGES:
        raise parser._DocumentError(parser.LIMIT)
    if re.search(r'^Encrypted:\s*yes', info, re.M | re.I):
        raise parser._DocumentError(parser.INVALID)
    pages = []
    size = 0
    language = None
    for first in range(1, int(count[1]) + 1, 25):
        end = min(first+24, int(count[1]))
        raw = parser._tool('pdftotext', '-enc', 'UTF-8', '-f', str(first), '-l', str(end), source, '-')
        chunk = raw.removesuffix('\f').split('\f')
        if len(chunk) != end-first+1:
            raise parser._DocumentError(parser.INVALID)
        for number, text in enumerate(chunk, first):
            text = text.strip()
            # A scan may already have a page number or short digital footer.
            if sum(c.isalnum() for c in text) < 8:
                language = language or _lang()
                Path('page.png').unlink(missing_ok=True)
                parser._tool('pdftoppm', '-f', str(number), '-l', str(number),
                             '-singlefile', '-gray', '-scale-to', '1800', '-png', source, 'page')
                scan = parser._tool('tesseract', 'page.png', 'stdout', '-l', language).strip()
                if len(scan) > len(text):
                    text = scan
            size += len(text) + 1
            if size > MAX_TEXT:
                raise parser._DocumentError(parser.LIMIT)
            pages.append(text)
    return '\f'.join(pages)


def _worker(source):
    import resource
    for key, cap in ((resource.RLIMIT_CPU, 90), (resource.RLIMIT_FSIZE, 16*parser.MIB),
                     (resource.RLIMIT_CORE, 0), (resource.RLIMIT_AS, 768*parser.MIB)):
        _, hard = resource.getrlimit(key)
        limit = cap if hard == resource.RLIM_INFINITY else min(cap, hard)
        resource.setrlimit(key, (limit, limit))
    suffix = Path(source).suffix
    if suffix == '.pdf':
        text = _pdf(source)
    elif suffix in ('.docx', '.dotx'):
        # This parser checks all members before reading XML and rejects macros,
        # doctypes, oversized archives and unsafe member paths.
        text = parser._docx(source)
        if not text.strip():
            language = _lang()
            parts = []
            with ZipFile(source) as archive:
                for item in archive.infolist():
                    ext = Path(item.filename).suffix.lower()
                    if not item.filename.startswith('word/media/') or ext not in IMAGES:
                        continue
                    if len(parts) >= 100 or item.file_size > parser.MAX_BYTES:
                        raise parser._DocumentError(parser.LIMIT)
                    data = archive.read(item)
                    _check(ext, data)
                    name = 'embedded'+ext
                    Path(name).write_bytes(data)
                    parts.append(parser._tool('tesseract', name, 'stdout', '-l', language))
                    if sum(map(len, parts)) > MAX_TEXT:
                        raise parser._DocumentError(parser.LIMIT)
            text = '\n'.join(parts)
    elif suffix == '.doc':
        text = parser._tool('antiword', '-m', 'UTF-8.txt', source)
    elif suffix in IMAGES:
        text = parser._tool('tesseract', source, 'stdout', '-l', _lang())
    else:
        raise ValueError(parser.INVALID)
    return _clean(text)


def _clean(text):
    text = text.replace('\0', '').strip()
    if not text:
        raise parser._DocumentError(parser.NO_TEXT)
    if len(text) > MAX_TEXT:
        raise parser._DocumentError(parser.LIMIT)
    return text


def extract(path: Path) -> str:
    """Return text only. Never echo external parser diagnostics or filenames."""
    try:
        path = Path(path)
        suffix = path.suffix.lower()
        if suffix not in MAGIC and suffix != '.txt':
            raise ValueError(parser.INVALID)
        if not stat.S_ISREG(path.lstat().st_mode):
            raise ValueError(parser.INVALID)
        with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), 'rb') as f:
            info = os.fstat(f.fileno())
            if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= LIMIT:
                raise ValueError(parser.LIMIT)
            data = f.read(LIMIT+1)
        if len(data) != info.st_size:
            raise ValueError(parser.INVALID)
        if suffix == '.txt':
            if b'\x00' in data:
                raise ValueError(parser.INVALID)
            return _clean(data.decode('utf-8-sig'))
        _check(suffix, data)
        with tempfile.TemporaryDirectory(prefix='mission-drive-') as folder:
            name = 'source'+suffix
            Path(folder, name).write_bytes(data)
            env = {'PATH': os.environ.get('PATH', os.defpath), 'HOME': folder, 'TMPDIR': folder,
                   'LC_ALL': 'C.UTF-8', 'OMP_THREAD_LIMIT': '1'}
            for key in ('TESSDATA_PREFIX', 'ANTIWORDHOME'):
                if key in os.environ:
                    env[key] = os.environ[key]
            with subprocess.Popen([sys.executable, '-I', str(Path(__file__).resolve()), name],
                                  cwd=folder, env=env, start_new_session=True, stdin=subprocess.DEVNULL,
                                  stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as proc:
                try:
                    out, _ = proc.communicate(timeout=TIMEOUT)
                except subprocess.TimeoutExpired:
                    try:
                        os.killpg(proc.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                    proc.wait()
                    raise ValueError(parser.TIME_LIMIT) from None
                if proc.returncode:
                    raise ValueError(out.decode() if proc.returncode == 2 else parser.INVALID)
                return _clean(out.decode())
    except (OSError, UnicodeError) as exc:
        raise ValueError(parser.INVALID) from exc


if __name__ == '__main__':
    try:
        sys.stdout.buffer.write(_worker(sys.argv[1]).encode())
    except Exception as error:
        msg = str(error) if isinstance(error, parser._DocumentError) else parser.INVALID
        sys.stdout.buffer.write(msg.encode())
        sys.exit(2)
