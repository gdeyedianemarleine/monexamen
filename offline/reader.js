'use strict';
const docs=/*DATA*/;
const app=document.getElementById('app'), el=id=>document.getElementById(id);
const esc=v=>String(v).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
const clean=s=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
const labels={situation:'Situation',objective:'Objectif',prior:'Avant de commencer',discovery:'À découvrir',text:'Cours',example:'Exemple',guided:'Méthode',practice:'À toi de jouer',remedy:'Point de vigilance',summary:'À retenir',next:'Pour aller plus loin'};
const filters={level:'',series:'',subject:'',query:''};
let page=0, done=new Set(), last=0;
const size=12;
const allSeries=[...new Set(docs.flatMap(d=>d.series))].sort();
function scope(d){
 return (!filters.level || d.level===filters.level) && (!filters.series || !d.series.length || d.series.includes(filters.series));
}
function matches(){
 const q=clean(filters.query);
 return docs.filter(d=>scope(d)&&(!filters.subject||filters.subject===d.subject)&&(!q||clean([d.title,d.skill,d.subject].join(' ')).includes(q)));
}
function select(id,title,options){
 return '<label>'+title+'<select id="'+id+'">'+options.map(([v,t])=>'<option value="'+esc(v)+'" '+(filters[id]===v?'selected':'')+'>'+esc(t)+'</option>').join('')+'</select></label>';
}
function show(html){app.innerHTML=html;app.focus();window.scrollTo(0,0)}
function home(){
 const subjects=[...new Set(docs.filter(scope).map(d=>d.subject))].sort((a,b)=>a.localeCompare(b,'fr'));
 show('<div class="hero"><small>HORS LIGNE · '+docs.length+' ACTIVITÉS</small><h1>Que veux-tu réviser ?</h1><p id="count"></p><button id="mix">Défi de 5 questions →</button></div>'+
 '<div class="filters">'+select('level','Niveau',[['','Tous les niveaux'],['BEPC','Troisième · BEPC'],['BAC','Terminale · BAC']])+
 (filters.level==='BAC'?select('series','Série',[['','Toutes les séries'],...allSeries.map(s=>[s,s])]):'')+
 select('subject','Matière',[['','Toutes les matières'],...subjects.map(s=>[s,s])])+
 '<label>Rechercher<input id="query" type="search" autocomplete="off" spellcheck="false" maxlength="90" placeholder="Ex. énergie" value="'+esc(filters.query)+'"></label></div>'+
 (filters.series?'<small>Les activités sans série précisée sont aussi affichées. F et GC2 sont des regroupements transversaux.</small>':'')+
 '<div id="results"></div>');
 for(const key of ['level','series','subject'])if(el(key))el(key).onchange=e=>{
  filters[key]=e.target.value;if(key==='level')filters.series='';if(key!=='subject')filters.subject='';page=0;home();el(key).focus();
 };
 el('query').oninput=e=>{filters.query=e.target.value;page=0;list()};
 el('mix').onclick=()=>quiz(shuffle(matches().flatMap(d=>questions(d).map(q=>({d,q})))).slice(0,5),null);
 list();
}
function list(){
 const items=matches(),pages=Math.ceil(items.length/size);
 el('count').textContent=items.length+' activité(s) · '+items.filter(d=>done.has(d.n)).length+' quiz de cours terminés';
 el('mix').disabled=!items.length;el('mix').textContent=items.length?'Défi express →':'Aucune question';
 el('results').innerHTML=items.length?'<div class="cards">'+items.slice(page*size,(page+1)*size).map(d=>
 '<button class="card" data-id="'+d.n+'"><span class="tag">'+esc(d.subject)+'</span>'+esc(d.title)+'<small>'+esc([d.level,...d.series].join(' · '))+(done.has(d.n)?' · Quiz terminé ✓':' · Ouvrir →')+'</small></button>').join('')+'</div>'+
 '<div class="row"><button id="prev" '+(!page?'disabled':'')+'>← Avant</button><span>'+(page+1)+' / '+pages+'</span><button id="next" '+(page+1===pages?'disabled':'')+'>Après →</button></div>':'<p>Aucun résultat. Modifie les filtres ou la recherche.</p>';
 if(!items.length)return;
 document.querySelectorAll('.card').forEach(b=>b.onclick=()=>{last=Number(b.dataset.id);read(docs[last-1])});
 for(const [id,delta] of [['prev',-1],['next',1]])el(id).onclick=()=>{page+=delta;list();document.querySelector('.card').focus();el('results').scrollIntoView()};
}
function back(){home();const b=document.querySelector('[data-id="'+last+'"]');if(b)b.focus()}
const questions=d=>d.blocks.filter(b=>b.type==='choice'||b.type==='gap');
function read(d){
 show('<button id="back">← Catalogue</button><article><h3>'+esc([d.level,...d.series,d.subject].join(' · '))+'</h3><h1>'+esc(d.title)+'</h1><p><small>'+esc(d.pages?'Repère DPFC · '+d.pages+' · '+d.status:'Révision complémentaire · Référentiel à confirmer')+'</small></p>'+
 d.blocks.map(b=>b.type==='card'?'<details><summary>'+esc(b.text)+'</summary>'+esc(b.answer)+'</details>':labels[b.type]?'<h2>'+labels[b.type]+'</h2><p>'+esc(b.text)+'</p>':'').join('')+
 '<button class="primary" id="start">Lancer le quiz · '+questions(d).length+' questions</button></article>');
 el('back').onclick=back;el('start').onclick=()=>quiz(questions(d).map(q=>({d,q})),d);
}
function shuffle(a){for(let i=a.length-1;i>0;--i){let j=Math.floor(Math.random()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a}
function quiz(set,lesson){
 let i=0,score=0,missed=[];
 const leave=()=>lesson?read(lesson):home();
 function step(){
  if(i===set.length){
   if(lesson&&set.length===questions(lesson).length)done.add(lesson.n);
   show('<section><h3>Résultat de la séance</h3><h1>'+score+' / '+set.length+'</h1><p>'+(missed.length?'À retravailler':'Bravo, toutes les réponses sont justes.')+'</p>'+
    missed.map(({d,q})=>'<details><summary>'+esc(d.title)+'</summary><p>'+esc(q.text)+'</p>'+esc(q.feedback)+'</details>').join('')+
    '<div class="row"><button id="leave">Retour</button><button class="primary" id="again">'+(missed.length?'Revoir mes erreurs':'Rejouer')+'</button></div></section>');
   el('leave').onclick=leave;el('again').onclick=()=>quiz(missed.length?missed:set,lesson);return;
  }
  const {d,q}=set[i],choice=q.type==='choice';
  show('<button id="leave">← Quitter le quiz</button><section><small>'+esc(d.title)+'</small><progress max="'+set.length+'" value="'+(i+1)+'"></progress><h3>Question '+(i+1)+' sur '+set.length+'</h3><p>'+esc(q.text)+'</p>'+
   (choice?q.options.map(t=>'<button class="option">'+esc(t)+'</button>').join(''):'<p>Réponds mentalement ou sur papier, puis compare avec le corrigé.</p><button id="reveal">Voir la réponse</button>')+'<div id="answer" aria-live="polite"></div></section>');
  el('leave').onclick=leave;
  function mark(ok){
   if(ok)score++;else missed.push({d,q});
   el('answer').innerHTML='<div class="feedback"><strong>'+(ok?'Bien joué !':'À retenir')+'</strong><p>'+esc(choice?q.options[q.answer]:q.answer)+'</p>'+esc(q.feedback)+'</div><button id="continue" class="primary">'+(i+1===set.length?'Mon résultat':'Question suivante →')+'</button>';
   el('continue').onclick=()=>{i++;step()};el('continue').focus();
  }
  if(choice){
   const buttons=document.querySelectorAll('.option');
   buttons.forEach((b,j)=>b.onclick=()=>{buttons.forEach(t=>t.disabled=true);buttons[q.answer].classList.add('good');if(j!==q.answer)b.classList.add('bad');mark(j===q.answer)});
  }else el('reveal').onclick=()=>{
   el('reveal').disabled=true;el('answer').innerHTML='<div class="feedback">'+esc(q.answer)+'</div><div class="row"><button id="no">À revoir</button><button id="yes">J’ai trouvé</button></div>';
   el('no').onclick=()=>mark(false);el('yes').onclick=()=>mark(true);
  };
 }
 step();
}
el('reset').onclick=()=>{done.clear();page=last=0;for(const key in filters)filters[key]='';home()};
home();
