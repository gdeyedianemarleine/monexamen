"""Link one original revision activity to every editorial progression group."""
import hashlib
from .build import HERE, block


def add_revisions(docs, groups, index):
    tasks={}
    for path in sorted((HERE/"revisions").glob("*.txt")):
        for line in path.read_text().splitlines():
            if not line.strip():
                continue
            key, *fields = line.strip().split("|")
            if key in tasks or len(fields)!=8 or not all(x.strip() for x in fields):
                raise ValueError(f"{path} · {key}")
            tasks[key]=fields
    expected = {g['id'] for g in groups}
    if expected != set(tasks):
        raise ValueError(f"Groupes sans correspondance {expected ^ set(tasks)}")
    for group in groups:
        key=group['id']
        title, course, example, question, correct, first, second, feedback=tasks[key]
        title='Révision · '+title
        if title in index:
            raise ValueError(title)
        options=[first,second]
        answer=hashlib.sha256(key.encode()).digest()[0]%3
        options.insert(answer,correct)
        index[title]=dict(status="revision",scope=group["scope"],topic=group["competency"],urls=[group["url"]])
        group["revision"]=title
        docs.append(dict(schema=1, title=title, subject=group["subject"], level=group["level"],
            skill=group["competency"],source=f"Révision originale · Progression DPFC 2026–2027 · {group['source']} p. {group['page']} · {group['scope']}",
            blocks=[block('situation',f"Question de départ • {question}"),
                    block('objective',group["competency"]),
                    block('text',course),block('example',example),
                    block('card',question,answer=correct+' — '+feedback),
                    block('choice',question,answer=answer,options=options,feedback=feedback),
                    block('summary',course),
                    block('remedy',f"Justifie la réponse « {correct} » avec l’exemple, puis explique pourquoi « {first} » ne convient pas.")]))
