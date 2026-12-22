import csv, hmac, io, os, re
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional
from fastapi import FastAPI, Depends, HTTPException, UploadFile, File, Query
from fastapi.responses import HTMLResponse
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from pydantic import BaseModel, Field
from sqlalchemy import create_engine, select, func, String, Integer, Text, DateTime
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, Session, sessionmaker

ROOT=Path(__file__).resolve().parent
URL=os.getenv("AGENT_DATABASE_URL",f"sqlite:///{ROOT/'data'/'cime_sales_ai.db'}")
if URL.startswith("sqlite:///"): Path(URL[10:]).expanduser().resolve().parent.mkdir(parents=True,exist_ok=True)
engine=create_engine(URL,connect_args={"check_same_thread":False} if URL.startswith("sqlite") else {},pool_pre_ping=True)
SessionLocal=sessionmaker(engine,expire_on_commit=False)
auth=HTTPBasic()
CONSENT={"unknown","granted","opted_out"}
STAGES={"new","to_qualify","qualified","customer","not_interested"}
KNOWLEDGE={"name":"CIME","tagline":"Gérer simplement. Décider mieux.","features":["Produits et stocks","Ventes et achats","Dépenses","Commandes et livraisons","Notifications","Équipe","Rapports","Android et Windows"],"plans":[{"name":"Découverte","price":0,"details":"Gratuit, jusqu'à 5 produits, fonctions de base"},{"name":"Basique","price":3000,"details":"2 membres, 300 produits, 1 500 opérations/mois"},{"name":"Standard","price":7500,"details":"5 membres, 1 000 produits, 5 000 opérations/mois"},{"name":"Complet","price":15000,"details":"10 membres, produits et opérations illimités"}],"annual":"12 mois au prix de 10 mensualités","website":"https://cime-vitrine.onrender.com/index.html","offers":"https://cime-vitrine.onrender.com/index.html#offres","downloads":"https://cime-vitrine.onrender.com/telechargements.html","faq":"https://cime-vitrine.onrender.com/faq.html","support":"https://cime-vitrine.onrender.com/assistance.html"}
class Base(DeclarativeBase): pass
class Prospect(Base):
 __tablename__="prospects"
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 name:Mapped[str]=mapped_column(String(160),nullable=False)
 phone:Mapped[str]=mapped_column(String(24),unique=True,index=True,nullable=False)
 business_type:Mapped[Optional[str]]=mapped_column(String(100))
 city:Mapped[Optional[str]]=mapped_column(String(100))
 source:Mapped[Optional[str]]=mapped_column(String(300))
 consent_status:Mapped[str]=mapped_column(String(20),default="unknown",nullable=False)
 consent_evidence:Mapped[Optional[str]]=mapped_column(Text)
 pipeline_status:Mapped[str]=mapped_column(String(24),default="new",nullable=False)
 notes:Mapped[Optional[str]]=mapped_column(Text)
 created_at:Mapped[datetime]=mapped_column(DateTime(timezone=True),default=lambda:datetime.now(timezone.utc))
 updated_at:Mapped[datetime]=mapped_column(DateTime(timezone=True),default=lambda:datetime.now(timezone.utc),onupdate=lambda:datetime.now(timezone.utc))
@asynccontextmanager
async def lifespan(app):
 Base.metadata.create_all(engine)
 yield
app=FastAPI(title="CIME Sales AI",version="0.1.0",lifespan=lifespan)
def admin(c:HTTPBasicCredentials=Depends(auth)):
 u=os.getenv("AGENT_ADMIN_USER","admin"); p=os.getenv("AGENT_ADMIN_PASSWORD","")
 if not p: raise HTTPException(503,"Configurez AGENT_ADMIN_PASSWORD.")
 if not(hmac.compare_digest(c.username.encode(),u.encode()) and hmac.compare_digest(c.password.encode(),p.encode())): raise HTTPException(401,"Identifiants invalides",headers={"WWW-Authenticate":"Basic"})
 return c.username
def dbdep():
 d=SessionLocal()
 try: yield d
 finally: d.close()
def phone(raw):
 s=re.sub(r"[^0-9+]","",raw or "")
 if s.startswith("00"): s="+"+s[2:]
 n=s[1:] if s.startswith("+") else s
 if len(n)==8:return "+226"+n
 if len(n)==11 and n.startswith("226"):return "+"+n
 raise ValueError("Numéro invalide : saisir 8 chiffres burkinabè ou un numéro international.")
class New(BaseModel):
 name:str=Field(min_length=1,max_length=160)
 phone:str
 business_type:Optional[str]=None
 city:Optional[str]=None
 source:Optional[str]=None
 consent_status:str="unknown"
 consent_evidence:Optional[str]=None
 pipeline_status:str="new"
 notes:Optional[str]=None
class Edit(BaseModel):
 name:Optional[str]=None
 business_type:Optional[str]=None
 city:Optional[str]=None
 source:Optional[str]=None
 consent_status:Optional[str]=None
 consent_evidence:Optional[str]=None
 pipeline_status:Optional[str]=None
 notes:Optional[str]=None
def data(p): return {k:getattr(p,k) for k in ("id","name","phone","business_type","city","source","consent_status","consent_evidence","pipeline_status","notes","created_at","updated_at")}
@app.get("/health")
def health(): return {"status":"ok"}
@app.get("/",response_class=HTMLResponse)
def home(_=Depends(admin)): return HTML
@app.get("/api/knowledge")
def knowledge(_=Depends(admin)): return KNOWLEDGE
@app.get("/api/summary")
def summary(_=Depends(admin),d:Session=Depends(dbdep)):
 c=lambda **kw:d.scalar(select(func.count()).select_from(Prospect).filter_by(**kw)) or 0
 return {"total":c(),"consent_granted":c(consent_status="granted"),"opted_out":c(consent_status="opted_out"),"qualified":c(pipeline_status="qualified"),"customers":c(pipeline_status="customer")}
@app.get("/api/prospects")
def listing(q:str=Query("",max_length=120),_=Depends(admin),d:Session=Depends(dbdep)):
 s=select(Prospect).order_by(Prospect.updated_at.desc()).limit(500)
 if q:
  x=f"%{q}%";s=select(Prospect).where(Prospect.name.ilike(x)|Prospect.phone.ilike(x)|Prospect.city.ilike(x)|Prospect.business_type.ilike(x)).order_by(Prospect.updated_at.desc()).limit(500)
 return [data(p) for p in d.scalars(s)]
@app.post("/api/prospects")
def add(x:New,_=Depends(admin),d:Session=Depends(dbdep)):
 if x.consent_status not in CONSENT or x.pipeline_status not in STAGES:raise HTTPException(422,"Statut invalide")
 try:n=phone(x.phone)
 except ValueError as e:raise HTTPException(422,str(e))
 if d.scalar(select(Prospect).where(Prospect.phone==n)):raise HTTPException(409,"Numéro déjà enregistré.")
 if x.consent_status=="granted" and not x.consent_evidence:raise HTTPException(422,"Une preuve de consentement est obligatoire.")
 p=Prospect(**x.model_dump(exclude={"phone"}),phone=n);d.add(p);d.commit();d.refresh(p);return data(p)
@app.patch("/api/prospects/{pid}")
def edit(pid:int,x:Edit,_=Depends(admin),d:Session=Depends(dbdep)):
 p=d.get(Prospect,pid)
 if not p:raise HTTPException(404,"Prospect introuvable")
 v=x.model_dump(exclude_unset=True)
 if v.get("consent_status") not in (None,*CONSENT) or v.get("pipeline_status") not in (None,*STAGES):raise HTTPException(422,"Statut invalide")
 if v.get("consent_status",p.consent_status)=="granted" and not v.get("consent_evidence",p.consent_evidence):raise HTTPException(422,"Preuve de consentement obligatoire.")
 for k,z in v.items():setattr(p,k,z)
 p.updated_at=datetime.now(timezone.utc);d.commit();d.refresh(p);return data(p)
@app.post("/api/import/csv")
async def imp(file:UploadFile=File(...),_=Depends(admin),d:Session=Depends(dbdep)):
 if not file.filename or not file.filename.lower().endswith(".csv"):raise HTTPException(415,"CSV attendu")
 raw=await file.read()
 if len(raw)>5000000:raise HTTPException(413,"5 Mo maximum")
 try:r=csv.DictReader(io.StringIO(raw.decode("utf-8-sig")))
 except UnicodeDecodeError:raise HTTPException(400,"CSV UTF-8 attendu")
 if not r.fieldnames or not {"name","phone"}.issubset(r.fieldnames):raise HTTPException(400,"Colonnes obligatoires : name, phone")
 a=b=c=0
 for row in r:
  try:
   n=phone(row.get("phone",""))
   if d.scalar(select(Prospect).where(Prospect.phone==n)):b+=1;continue
   consent=(row.get("consent_status") or "unknown").strip().lower()
   if consent not in CONSENT:consent="unknown"
   evidence=(row.get("consent_evidence") or "").strip() or None
   if consent=="granted" and not evidence:consent="unknown"
   d.add(Prospect(name=(row.get("name") or "Sans nom")[:160],phone=n,business_type=row.get("business_type") or None,city=row.get("city") or None,source=row.get("source") or None,consent_status=consent,consent_evidence=evidence,notes=row.get("notes") or None));a+=1
  except ValueError:c+=1
 d.commit();return {"created":a,"duplicates":b,"invalid":c}
@app.get("/api/prospects/{pid}/draft")
def draft(pid:int,_=Depends(admin),d:Session=Depends(dbdep)):
 p=d.get(Prospect,pid)
 if not p:raise HTTPException(404,"Prospect introuvable")
 if p.consent_status!="granted" or not p.consent_evidence:raise HTTPException(403,"Brouillon bloqué sans consentement documenté.")
 first=p.name.split()[0]
 return {"phone":p.phone,"message":f"Bonjour {first},\\n\\nJe vous contacte au sujet de CIME, une application conçue pour simplifier la gestion d'une activité commerciale : produits, stocks, ventes, achats, dépenses, commandes, livraisons et rapports.\\n\\nUne formule Découverte gratuite est disponible. Détails : {KNOWLEDGE['website']}\\n\\nSouhaitez-vous que je vous explique comment CIME pourrait s'intégrer à votre commerce ?"}
HTML=r"""<!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>CIME Sales AI</title><style>body{font:15px Arial;background:#f3f5f9;color:#17243a;margin:0}.w{max-width:1100px;margin:auto;padding:22px}.panel,.card{background:white;border:1px solid #e2e7ef;border-radius:12px;padding:16px;margin:12px 0}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:10px}.num{font-size:27px;font-weight:bold}input,select,textarea,button{padding:10px;border:1px solid #d7deea;border-radius:8px;font:inherit}button{background:#18355f;color:white;cursor:pointer}.form{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:8px}.muted{color:#68758a}.notice{background:#fff4d7;padding:10px;border-radius:8px}table{width:100%;border-collapse:collapse}td,th{text-align:left;padding:9px;border-bottom:1px solid #eee;font-size:13px}.scroll{overflow:auto}</style><div class="w"><h1>CIME Sales AI</h1><p class="muted">CRM commercial · Burkina Faso</p><div id="stats" class="grid"></div><section class="panel"><h3>Ajouter un prospect</h3><form id="add" class="form"><input name="name" placeholder="Commerce / contact" required><input name="phone" placeholder="Téléphone (+226…)" required><input name="business_type" placeholder="Type de commerce"><input name="city" placeholder="Ville"><input name="source" placeholder="Source"><select name="consent_status"><option value="unknown">Consentement inconnu</option><option value="granted">Accord documenté</option><option value="opted_out">Désinscription</option></select><input name="consent_evidence" placeholder="Preuve de consentement"><textarea name="notes" placeholder="Notes"></textarea><button>Enregistrer</button></form></section><section class="panel"><h3>Importer CSV</h3><input type="file" id="csv" accept=".csv"><button id="import">Importer</button><p id="result" class="muted"></p><small>Colonnes : name, phone, business_type, city, source, consent_status, consent_evidence, notes</small></section><section class="panel"><h3>Prospects</h3><input id="q" placeholder="Rechercher…"><p class="notice">Aucun message n'est envoyé automatiquement. Un numéro public n'est pas une preuve de consentement.</p><div class="scroll"><table><thead><tr><th>Commerce</th><th>Téléphone</th><th>Ville</th><th>Consentement</th><th>Étape</th><th>Action</th></tr></thead><tbody id="rows"></tbody></table></div></section><section class="panel"><h3>Offres CIME</h3><p>Découverte gratuit · Basique 3 000 F CFA/mois · Standard 7 500 F CFA/mois · Complet 15 000 F CFA/mois. Annuel : 12 mois au prix de 10 mensualités.</p><a href="https://cime-vitrine.onrender.com/index.html">Vitrine CIME</a> · <a href="https://cime-vitrine.onrender.com/index.html#offres">Offres</a> · <a href="https://cime-vitrine.onrender.com/faq.html">FAQ</a></section></div><script>
const $=s=>document.querySelector(s),esc=s=>String(s||"").replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
async function api(u,o={}){let r=await fetch(u,o),d={};try{d=await r.json()}catch{}if(!r.ok)throw Error(d.detail||r.statusText);return d}
async function refresh(){let s=await api("/api/summary");$("#stats").innerHTML=[["Prospects",s.total],["Accords",s.consent_granted],["Qualifiés",s.qualified],["Clients",s.customers],["Désinscriptions",s.opted_out]].map(x=>'<div class="card">'+x[0]+'<div class="num">'+x[1]+"</div></div>").join("");let a=await api("/api/prospects?q="+encodeURIComponent($("#q").value));$("#rows").innerHTML=a.map(p=>'<tr><td>'+esc(p.name)+'</td><td>'+esc(p.phone)+'</td><td>'+esc(p.city)+'</td><td>'+esc(p.consent_status)+'</td><td><select onchange="stage('+p.id+',this.value)">'+["new","to_qualify","qualified","customer","not_interested"].map(v=>'<option '+(p.pipeline_status===v?"selected":"")+' value="'+v+'">'+v+"</option>").join("")+'</select></td><td><button onclick="draft('+p.id+')" '+(p.consent_status!=="granted"?"disabled":"")+'>Brouillon</button></td></tr>').join("")||"<tr><td>Aucun prospect</td></tr>"}
window.stage=async(id,v)=>{try{await api("/api/prospects/"+id,{method:"PATCH",headers:{"Content-Type":"application/json"},body:JSON.stringify({pipeline_status:v})});refresh()}catch(e){alert(e.message)}};
window.draft=async id=>{try{let x=await api("/api/prospects/"+id+"/draft");prompt("Brouillon à relire et envoyer manuellement",x.message)}catch(e){alert(e.message)}};
$("#add").onsubmit=async e=>{e.preventDefault();try{await api("/api/prospects",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(Object.fromEntries(new FormData(e.target)))});e.target.reset();refresh()}catch(x){alert(x.message)}};
$("#q").oninput=()=>refresh();$("#import").onclick=async()=>{let f=$("#csv").files[0];if(!f)return alert("Choisissez un CSV");let d=new FormData();d.append("file",f);try{let x=await api("/api/import/csv",{method:"POST",body:d});$("#result").textContent="Créés "+x.created+" · doublons "+x.duplicates+" · invalides "+x.invalid;refresh()}catch(e){alert(e.message)}};refresh().catch(e=>alert(e.message));
</script></html>"""
