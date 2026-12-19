from pathlib import Path
import sqlite3
import tempfile
from unittest import TestCase
from ops.drive_import import catalogue
from ops.seed_studio import chunks, populate
import json


class Materials(TestCase):
    def test_nested_drive(self):
        folder='X'*30
        sub='Y'*30
        file='A'*31
        def view(url, limit):
            if url.endswith(folder):
                return f'<div id="entry-{sub}"><a href="https://drive.google.com/drive/folders/{sub}"><div class="flip-entry-title">3e</div>'.encode()
            return f'<div id="entry-{file}"><div class="flip-entry-title">Cours &amp; devoir.pdf</div>'.encode()
        self.assertEqual(catalogue(folder, view),{file:'3e/Cours & devoir.pdf'})
        with self.assertRaises(ValueError):
            catalogue('http://localhost',view)

    def test_long_document(self):
        text='a'*130000+'\n'+'b'*110000
        parts=list(chunks(text))
        self.assertTrue(all(len(part)<=100000 for part in parts))
        self.assertEqual(''.join(parts).replace('\n',''),text.replace('\n',''))

    def test_reimport(self):
        db=sqlite3.connect(':memory:')
        db.row_factory=sqlite3.Row
        db.execute('CREATE TABLE versions (id TEXT PRIMARY KEY,version INTEGER,revision INTEGER,state TEXT,content TEXT,note TEXT)')
        with tempfile.TemporaryDirectory() as path:
            folder=Path(path)
            item=dict(id='f'*64,title='Forces',level='BEPC',subject='Physique-Chimie',kind='Cours',series=[])
            catalog=folder/'classes.json'
            catalog.write_text(json.dumps([item]))
            (folder/(item['id']+'.txt')).write_text('Le poids se mesure en newtons.')
            for count in (1,0):
                self.assertEqual(populate(db,catalog,folder,{}),(599,count,count))
            self.assertEqual(db.execute('select count(*) from teaching_sources').fetchone()[0],1)
            self.assertEqual(db.execute('select count(*) from versions').fetchone()[0],599)
        db.close()

    def test_review_batches(self):
        import hashlib
        from zipfile import ZipFile
        from collecte import prepare
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)
            (path/'files').mkdir()
            rows={}
            for i in range(12):
                data=b'%PDF-1.7'+str(i).encode()
                key=hashlib.sha256(data).hexdigest()
                (path/'files'/(key+'.pdf')).write_bytes(data)
                rows[i]=dict(name='../../épreuve.pdf',sha256=key,status='review',bytes=len(data))
            rows[12]=rows[2]
            rows[13]=dict(status='unavailable')
            (path/'incoming.json').write_text(json.dumps(rows))
            known={rows[0]['sha256']}
            self.assertEqual(prepare(path,known),(11,2,1))
            self.assertEqual(prepare(path,known),(11,2,1))
            sizes=[]
            for archive in path.glob('*.zip'):
                with ZipFile(archive) as z:
                    sizes.append(len(z.namelist()))
                    self.assertTrue(all('/' not in name for name in z.namelist()))
            self.assertEqual(sorted(sizes),[1,10])
