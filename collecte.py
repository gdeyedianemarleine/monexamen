"""Run a Drive refresh in the background while using the private studio."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from zipfile import ZIP_STORED, ZipFile

ROOT=Path(__file__).resolve().parent


def prepare(folder,known):
    """Build review batches. Drive names are metadata and never filesystem paths."""
    data=json.loads((folder/'incoming.json').read_text())
    pending={}
    skipped=0
    for row in data.values():
        if row.get('status')!='review':
            skipped+=1
            continue
        digest=row['sha256']
        if digest in known or digest in pending:
            continue
        ext=Path(row['name']).suffix.lower()
        if ext not in ('.pdf','.doc','.docx') or row['bytes']>8*1024*1024:
            skipped+=1
            continue
        if not re.fullmatch('[0-9a-f]{64}',digest):
            raise ValueError('Référence invalide.')
        source=folder/'files'/(digest+ext)
        if source.is_symlink() or hashlib.sha256(source.read_bytes()).hexdigest()!=digest:
            raise ValueError('Document à contrôler.')
        label=re.sub(r'[^\w .()–-]', '_',Path(row['name']).stem).strip(' .')[:105]
        pending[digest]=(source,label+ext)
    batches=[]
    items=sorted(pending)
    for i in range(0,len(items),10):
        lot=items[i:i+10]
        key=hashlib.sha256(''.join(lot).encode()).hexdigest()[:20]
        target=folder/('Supports-'+key+'.zip')
        with tempfile.NamedTemporaryFile(dir=folder,delete=False) as tmp:
            with ZipFile(tmp,'w',compression=ZIP_STORED) as archive:
                for n,digest in enumerate(lot,1):
                    path,title=pending[digest]
                    archive.write(path,f'{n:02d} - {title}')
        Path(tmp.name).replace(target)
        batches.append(target)
    return len(pending),len(batches),skipped


def refresh():
    config=ROOT/'bibliotheque-privee'/'collecte.json'
    settings=json.loads(config.read_text()) if config.is_file() else {}
    folder_id=os.getenv('MISSION_DRIVE_FOLDER') or settings.get('folder')
    if not folder_id:
        raise SystemExit('Aucun dossier Drive configuré.')
    if not re.fullmatch('[A-Za-z0-9_-]{18,110}',folder_id):
        raise SystemExit('Référence de dossier incorrecte.')
    inbox=Path.home()/'.mission-studio'/('reception-'+hashlib.sha256(folder_id.encode()).hexdigest()[:10])
    os.umask(0o077)
    inbox.mkdir(mode=0o700,parents=True,exist_ok=True)
    print('Réception privée',inbox,flush=True)
    result=subprocess.run([sys.executable,str(ROOT/'ops/drive_import.py'),str(inbox)],
                          env={**os.environ,'MISSION_DRIVE_FOLDER':folder_id})
    if result.returncode not in (0,2):
        raise SystemExit('Synchronisation incomplète. Vérifiez le partage et la connexion.')
    new,lots,failed=prepare(inbox,set(settings.get('known',[])))
    print(new,'supports à relire dans',lots,'lots ZIP.',failed,'fichiers à contrôler.',flush=True)
    return result.returncode


if __name__=='__main__':
    sys.exit(refresh())
