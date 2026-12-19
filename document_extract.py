"""Import text only. Run parsers outside the threaded HTTP service."""

import os
from pathlib import Path
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
from xml.parsers import expat
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

MIB = 1024 * 1024
MAX_BYTES = 8 * MIB
MAX_TEXT = 1_000_000
MAX_PAGES = 100
MAX_OCR = 15
TIMEOUT = 45
INVALID = "Document illisible, endommagé ou protégé par mot de passe."
LIMIT = "Document trop complexe. Scindez-le en plusieurs fichiers."
TIME_LIMIT = "Délai d’extraction dépassé. Réduisez le nombre de pages."
NO_TEXT = "Aucun texte lisible dans ce document."


def extract(filename: str, data: bytes) -> str:
    """Return plain text without evaluating macros or writing user-supplied paths."""
    if not isinstance(filename, str) or not isinstance(data, bytes) or not data:
        raise ValueError("Sélectionnez un document non vide.")
    if len(data) > MAX_BYTES:
        raise ValueError("Le document dépasse la limite de 8 Mio.")
    suffix = Path(filename).suffix.lower()
    magic = {".pdf": b"%PDF-", ".doc": bytes.fromhex("d0cf11e0a1b11ae1"), ".docx": b"PK\x03\x04",
             ".png": b"\x89PNG\r\n\x1a\n", ".jpg": b"\xff\xd8\xff", ".jpeg": b"\xff\xd8\xff",
             ".webp": b"RIFF"}
    if suffix not in magic:
        raise ValueError("Formats acceptés : PDF, DOC, DOCX, JPEG, PNG et WebP.")
    if not data.startswith(magic[suffix]) or (suffix == '.webp' and data[8:12] != b'WEBP'):
        raise ValueError("Le contenu ne correspond pas au format annoncé.")
    try:
        with tempfile.TemporaryDirectory(prefix="mission-import-") as folder:
            source = Path(folder, "source" + suffix)
            source.write_bytes(data)
            env = {
                "PATH": os.environ.get("PATH", os.defpath),
                "HOME": folder, "TMPDIR": folder, "LC_ALL": "C.UTF-8",
                "OMP_THREAD_LIMIT": "1",
            }
            for name in ("TESSDATA_PREFIX", "ANTIWORDHOME"):
                if name in os.environ:
                    env[name] = os.environ[name]
            with subprocess.Popen(
                [sys.executable, "-I", str(Path(__file__).resolve()), source.name],
                cwd=folder, env=env, start_new_session=True,
                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
            ) as worker:
                try:
                    output, _ = worker.communicate(timeout=TIMEOUT)
                except subprocess.TimeoutExpired:
                    if os.name == "posix":
                        try:
                            os.killpg(worker.pid, signal.SIGKILL)
                        except ProcessLookupError:
                            pass
                    else:
                        worker.kill()
                    worker.wait()
                    raise ValueError(TIME_LIMIT) from None
                if worker.returncode:
                    message = output.decode("utf-8", "replace") if worker.returncode == 2 else ""
                    raise ValueError(message or INVALID)
                return output.decode("utf-8")
    except OSError:
        raise ValueError("Extraction indisponible sur ce serveur.") from None


class _DocumentError(ValueError):
    """Safe error for display to the author."""


def _docx(source):
    with ZipFile(source) as archive:
        items = archive.infolist()
        if len(items) > 1024 or sum(i.file_size for i in items) > 32 * MIB:
            raise _DocumentError(LIMIT)
        names = set()
        for item in items:
            name = item.filename
            if (name.startswith("/") or "\\" in name or ".." in name.split("/")
                    or ":" in name or name in names or item.flag_bits & 1
                    or stat.S_ISLNK(item.external_attr >> 16)
                    or item.compress_type not in (ZIP_DEFLATED, ZIP_STORED)
                    or name.lower().endswith("vbaproject.bin")):
                raise _DocumentError("Archive Word non prise en charge.")
            names.add(name)
        # No archive extraction, hyperlinks, media, relationships or embedded files.
        part = archive.getinfo("word/document.xml")
        if part.file_size > MAX_BYTES or part.file_size > max(1, part.compress_size) * 200:
            raise _DocumentError(LIMIT)
        parser = expat.ParserCreate(namespace_separator=" ")
        text = []
        depth = 0
        count = 0
        inside_text = False

        def reject(*_):
            raise _DocumentError("Déclarations XML interdites dans ce document.")

        def start(tag, attrs):
            nonlocal depth, count, inside_text
            depth += 1
            count += 1
            if depth > 128 or count > 250000:
                raise _DocumentError(LIMIT)
            local = tag.split()[-1]
            if depth == 1 and local != "document":
                raise _DocumentError(INVALID)
            inside_text = local == "t"
            if local in ("br", "cr", "tab"):
                text.append("\t" if local == "tab" else "\n")

        def end(tag):
            nonlocal depth, inside_text
            depth -= 1
            inside_text = False
            if tag.split()[-1] == "p":
                text.append("\n")

        parser.StartDoctypeDeclHandler = reject
        parser.ExternalEntityRefHandler = reject
        parser.StartElementHandler = start
        parser.EndElementHandler = end
        parser.CharacterDataHandler = lambda chunk: text.append(chunk) if inside_text else None
        parser.Parse(archive.read(part), True)
        return "".join(text)


def _tool(program, *args):
    if not shutil.which(program):
        if program == "antiword":
            raise _DocumentError("antiword est absent. Convertissez le fichier DOC en DOCX.")
        raise _DocumentError(f"L’outil {program} est absent du serveur.")
    output = Path("result")
    with output.open("wb") as stream:
        rc = subprocess.call([program, *args], stdout=stream, stderr=subprocess.DEVNULL)
    if rc:
        raise _DocumentError(INVALID)
    if output.stat().st_size > 4 * MIB:
        raise _DocumentError(LIMIT)
    return output.read_text(encoding="utf-8", errors="replace")


def _pdf(source):
    raw = _tool("pdftotext", "-enc", "UTF-8", "-l", str(MAX_PAGES + 1), source, "-")
    pages = raw.removesuffix("\f").split("\f")
    if len(pages) > MAX_PAGES:
        raise _DocumentError("Limite de 100 pages par PDF.")
    scans = [i for i, text in enumerate(pages) if not text.strip()]
    if scans:
        if len(scans) > MAX_OCR:
            raise _DocumentError("Limite de 15 pages à reconnaître par OCR. Scindez le PDF.")
        if not all(shutil.which(n) for n in ("tesseract", "pdftoppm")):
            if raw.strip():
                return "\n\n".join(pages)
            raise _DocumentError("OCR indisponible. Installez Tesseract et pdftoppm pour lire les scans.")
        langs = _tool("tesseract", "--list-langs").splitlines()
        lang = next((code for code in ("fra", "eng") if code in langs), None)
        if not lang:
            raise _DocumentError("Installez les données OCR de Tesseract en français.")
        for i in scans:
            Path("scan.png").unlink(missing_ok=True)
            _tool("pdftoppm", "-f", str(i + 1), "-singlefile", "-gray",
                  "-scale-to", "1800", "-png", source, "scan")
            pages[i] = _tool("tesseract", "scan.png", "stdout", "-l", lang)
            if sum(map(len, pages)) > MAX_TEXT:
                raise _DocumentError(LIMIT)
    return "\n\n".join(pages)


def _worker(source):
    # Set resource limits in this dedicated process, never via preexec_fn in a thread.
    if os.name == "posix":
        import resource
        for key, cap in ((resource.RLIMIT_CPU, 25), (resource.RLIMIT_FSIZE, 8 * MIB),
                         (resource.RLIMIT_CORE, 0), (resource.RLIMIT_AS, 512 * MIB)):
            _, hard = resource.getrlimit(key)
            limit = cap if hard == resource.RLIM_INFINITY else min(cap, hard)
            resource.setrlimit(key, (limit, limit))
    if source == "source.docx":
        text = _docx(source)
    elif source == "source.doc":
        text = _tool("antiword", "-m", "UTF-8.txt", source)
    elif source in ("source.png", "source.jpg", "source.jpeg", "source.webp"):
        langs = _tool("tesseract", "--list-langs").splitlines()
        lang = next((code for code in ("fra", "eng") if code in langs), None)
        if not lang:
            raise _DocumentError("Installez les données OCR de Tesseract en français.")
        text = _tool("tesseract", source, "stdout", "-l", lang)
    elif source == "source.pdf":
        text = _pdf(source)
    else:
        raise _DocumentError(INVALID)
    text = text.replace("\x00", "").strip()
    if not text:
        raise _DocumentError(NO_TEXT)
    if len(text) > MAX_TEXT:
        raise _DocumentError(LIMIT)
    return text


if __name__ == "__main__":
    try:
        result = _worker(sys.argv[1])
    except Exception as error:
        # Never relay parser diagnostics, paths or untrusted archive member names.
        message = str(error) if isinstance(error, _DocumentError) else INVALID
        sys.stdout.buffer.write(message.encode("utf-8"))
        sys.exit(2)
    sys.stdout.buffer.write(result.encode("utf-8"))
