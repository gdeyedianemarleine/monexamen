"""Associate verified BEPC originals with their transcripts and export stamped papers."""
import argparse
from hashlib import sha256
import os
from pathlib import Path
import sqlite3
from zipfile import ZipFile, ZIP_DEFLATED
import fitz
from extract_bepc import papers
from watermark_exports import private, label, stamped


def export(folder, database, dest):
    private(folder)
    private(database)
    private(dest)
    if not database.is_file():
        raise FileNotFoundError(database)
    with sqlite3.connect(database) as db, ZipFile(dest,'x',ZIP_DEFLATED) as archive:
        db.execute('PRAGMA foreign_keys=ON')
        db.execute('CREATE TABLE IF NOT EXISTS paper_pages(source_id TEXT PRIMARY KEY REFERENCES sources,first_page INTEGER,last_page INTEGER)')
        seen=set()
        for row,path,pages,digest in papers(folder):
            if digest not in seen:
                db.execute('INSERT OR IGNORE INTO originals VALUES(?,?,?)',(digest,'.pdf',path.read_bytes()))
                seen.add(digest)
            uid=sha256((digest+'#'+str(pages[0])).encode()).hexdigest()
            key=sha256(('Annale'+uid).encode()).hexdigest()[:24]
            assert db.execute("SELECT title,sha256 FROM sources WHERE id=?",(key,)).fetchone()==(row['title'],digest)
            db.execute('INSERT OR REPLACE INTO paper_pages VALUES(?,?,?)',(key,pages[0],pages[-1]))
            with fitz.open(path) as original:
                if original.needs_pass or not original.permissions & fitz.PDF_PERM_MODIFY:
                    raise ValueError(path.name)
                original.select([p-1 for p in pages])
                name=f"{row['year']}/{label(row['subject'])}/{label(row['title'])}-{key[:6]}.pdf"
                archive.writestr(name,stamped(original))
        print(len(seen),'originaux,',len(archive.namelist()),'sujets')


if __name__=='__main__':
    os.umask(0o077)
    parser=argparse.ArgumentParser(description=__doc__)
    for k in ('folder','database','dest'):
        parser.add_argument(k,type=Path)
    export(**vars(parser.parse_args()))
