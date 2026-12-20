"""Convert recognizable exercise statements to independent, verified problems."""
import re
from math import comb
from fractions import Fraction


def cases(row):
    text = ' '.join(row['text'].replace('’', "'").split()).lower()
    lv, subject = row['level'], row['subject']
    if (lv, subject) == ('BEPC','Physique-Chimie'):
        falling = re.search(r'masse m = (\d{1,3}) kg tombe.{0,55}? à (\d{1,2}) m du sol à la vitesse v = (\d{1,2}) m/s.{0,60}?g = (\d{1,2}) n/kg',text)
        if falling:
            m,h,v,g=map(int,falling.groups())
            kinetic=m*v*v//2
            potential=m*g*h
            if min(m,h,v,g)>0 and m*v*v%2==0:
                yield ['Énergie d’un objet en chute',
                       f'Un corps de {m} kg passe à {h} m du sol à {v} m/s. Prends g = {g} N/kg. Son énergie mécanique additionne son énergie de mouvement et son énergie de position.',
                       f'Prends le sol comme référence. L’énergie potentielle vaut mgh = {m} × {g} × {h} = {potential} J.',
                       'Quelle est son énergie cinétique à cet instant ?',f'{kinetic} J',f'{2*kinetic} J',f'{3*kinetic} J',
                       f'Ec = mv²/2 = {m} × {v}² ÷ 2 = {kinetic} J.',
                       'Combien vaut son énergie mécanique en joules ?',str(kinetic+potential),
                       f'Em = Ec + Ep = {kinetic} + {potential} = {kinetic+potential} J.']
        stairs = re.search(r'masse m = (\d{1,3}) kg met (\d{1,3}) secondes .{0,120}?hauteur h = (\d{1,2}) m.{0,28}?g = (\d{1,2}) n/kg',text)
        if stairs:
            m,t,h,g=map(int,stairs.groups())
            work=m*g*h
            if min(work,t)>0:
                yield ['Le poids dans un escalier',
                       f'Une personne de {m} kg monte de {h} m en {t} s. Prends g = {g} N/kg. Le poids est dirigé vers le bas, à l’opposé de la montée.',
                       f'Le poids vaut mg = {m*g} N. La montée représente une variation de hauteur positive.',
                       'Quel travail fournit le poids ?',f'−{work} J',f'+{work} J','0 J',
                       f'Le travail est résistant. W = −mgh = −{work} J.',
                       'Calcule la puissance moyenne du poids en W, arrondie à l’entier le plus proche.',str(round(-work/t)),
                       f'La puissance moyenne vaut −{work} ÷ {t}, soit environ {round(-work/t)} W.']
    if (lv,subject)==('BAC','Mathématiques'):
        urn=re.search(r'(\d{1,2}) boules noires\s*,\s*(\d{1,2}) boules blanches et (\d{1,2}) boules rouges',text)
        if urn:
            a,b,c=map(int,urn.groups())
            n=a+b+c
            if n>3 and min(a,b,c)>0:
                yield ['Trois boules, deux modes de tirage',
                       f'Une urne contient {a} boules noires, {b} blanches et {c} rouges. On distingue les {n} boules et on en choisit trois sans remise.',
                       f'En tirant une première boule, il reste {n-1} choix pour la deuxième puis {n-2} pour la troisième.',
                       'Combien de tirages ordonnés différents peut-on obtenir ?',str(n*(n-1)*(n-2)),str(n**3),str(comb(n,3)),
                       f'Il faut multiplier les choix successifs, soit {n} × {n-1} × {n-2}.',
                       'Combien de groupes de trois boules peut-on former si on ignore l’ordre ?',str(comb(n,3)),
                       f'Chaque groupe apparaît dans 3 × 2 × 1 ordres. On divise {n*(n-1)*(n-2)} par 6.']
        rates=re.search(r'(\d{1,2}) % de la population a été vaccinée.{0,110}?(\d{1,2}) % de la population vaccinée a la maladie. (\d{1,2}) % de la population non vaccinée',text)
        if rates:
            x,y,z=map(int,rates.groups())
            p=Fraction(x*y+(100-x)*z,100)
            if p.denominator==1 and 0<y<p<z:
                yield ['Construire un arbre pondéré',
                       f'Dans une enquête fictive, le groupe A représente {x} % des personnes. Une caractéristique est observée chez {y} % du groupe A et {z} % du reste.',
                       f'Sur 10 000 personnes, {100*x} appartiennent à A. Parmi elles, {x*y} présentent la caractéristique.',
                       'Quel pourcentage de la population entière présente cette caractéristique ?',f'{p} %',f'{y} %',f'{z} %',
                       f'Les deux branches donnent {x*y} et {(100-x)*z} personnes sur 10 000, soit {p} %.',
                       'Sur 10 000 personnes, combien présentent cette caractéristique sans appartenir au groupe A ?',str((100-x)*z),
                       f'Le complément de A contient {100*(100-x)} personnes. On en prend {z} %.']
