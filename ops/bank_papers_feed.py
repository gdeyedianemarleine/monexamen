"""Revision advice for each dated BEPC paper. OCR originals stay on device."""
from hashlib import sha256
import json
from pathlib import Path

ASSETS=Path(__file__).resolve().parents[1]/'mobile/assets'
GUIDES={
    'EDHC':'Repère la situation, les droits et devoirs en jeu et les personnes concernées. Propose une action réalisable et justifie son effet sur la communauté.',
    'Français':'Entoure le verbe de chaque consigne. Justifie ton interprétation avec une expression du texte. Relis séparément les accords et la ponctuation.',
    'Anglais':'Underline the key words in each question. Find a clue in the passage, then answer in your own words. Check the subject and the tense of each verb.',
    'Allemand':'Repère qui agit, où et quand. Pour chaque réponse, contrôle la position du verbe conjugué et les marques de cas.',
    'Espagnol':'Busca primero quién habla, dónde y cuándo. Cita un indicio del texto para justificar tu respuesta. Revisa las tildes y los tiempos verbales.',
    'Histoire-Géographie':'Identifie la nature, la date et le thème du document. Distingue les informations observées de leur interprétation et justifie chaque conclusion par un exemple daté ou situé.',
    'Mathématiques':'Note les hypothèses et la grandeur recherchée. Énonce la propriété choisie, vérifie ses conditions et contrôle le résultat par substitution ou estimation.',
    'Physique-Chimie':'Recense les données et convertis les unités. Écris la relation littérale avant de remplacer les symboles par les valeurs. Indique l’unité et vérifie l’ordre de grandeur.',
    'Sciences de la Vie et de la Terre':'Distingue observation, interprétation et conclusion. Justifie chaque comparaison par deux valeurs ou deux observations et précise les conditions étudiées.',
    'Éducation musicale':'Repère la clé, la mesure et les indications de mouvement. Pour vérifier le rythme, additionne les durées de chaque mesure en incluant les silences.',
}


def guides():
    docs=json.loads((ASSETS/'documents.json').read_bytes())
    for paper in json.loads((ASSETS/'epreuves.json').read_bytes()):
        if paper['exam']!='BEPC' or paper['kind']!='annale':
            continue
        ref=docs[paper['url']]['id']
        uid=sha256((ref+'#'+str(paper['page'])).encode()).hexdigest()
        local=sha256(('Annale'+uid).encode()).hexdigest()[:24]
        title,subject,year=paper['title'],paper['subject'],str(paper['year'])
        yield dict(id=sha256(('guide'+uid).encode()).hexdigest()[:24],
                   origin=local,title=title,subject=subject,kind='Annale',year=year,
                   watermark='MISSION BEPC & BAC',level='BEPC',series=[],
                   sections=[['Méthode de relecture',f'BEPC {year} · {title}\n\n'+GUIDES[subject]]],
                   count=1,quiz=[],questions=0,related=[])
