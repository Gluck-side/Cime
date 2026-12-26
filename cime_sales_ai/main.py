import csv, hmac, io, json, os, re, urllib.error, urllib.request
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional
from fastapi import FastAPI, Depends, HTTPException, UploadFile, File, Query
from fastapi.responses import HTMLResponse
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from pydantic import BaseModel, Field
from sqlalchemy import create_engine, select, func, String, Integer, Text, DateTime, UniqueConstraint, text, inspect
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
class Activity(Base):
 __tablename__="activities"
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 key:Mapped[str]=mapped_column(String(48),unique=True,index=True,nullable=False)
 name:Mapped[str]=mapped_column(String(120),nullable=False)
 status:Mapped[str]=mapped_column(String(16),default="draft",nullable=False)
 language:Mapped[str]=mapped_column(String(24),default="fr",nullable=False)
 target_profile:Mapped[str]=mapped_column(Text,default="{}",nullable=False)
 offers:Mapped[str]=mapped_column(Text,default="[]",nullable=False)
 source_urls:Mapped[str]=mapped_column(Text,default="[]",nullable=False)
 knowledge_text:Mapped[str]=mapped_column(Text,default="",nullable=False)
 daily_limit:Mapped[int]=mapped_column(Integer,default=10,nullable=False)
 channel_label:Mapped[str]=mapped_column(String(80),default="Non configuré",nullable=False)
 mode:Mapped[str]=mapped_column(String(20),default="draft",nullable=False)
 created_at:Mapped[datetime]=mapped_column(DateTime(timezone=True),default=lambda:datetime.now(timezone.utc))
 updated_at:Mapped[datetime]=mapped_column(DateTime(timezone=True),default=lambda:datetime.now(timezone.utc),onupdate=lambda:datetime.now(timezone.utc))
class Prospect(Base):
 __tablename__="prospects"
 __table_args__=(UniqueConstraint("activity_id","phone",name="uq_prospect_activity_phone"),)
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 activity_id:Mapped[int]=mapped_column(Integer,index=True,nullable=False,default=1)
 name:Mapped[str]=mapped_column(String(160),nullable=False)
 phone:Mapped[str]=mapped_column(String(24),index=True,nullable=False)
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
 with engine.begin() as conn:
  cols={x["name"] for x in inspect(engine).get_columns("prospects")}
  if "activity_id" not in cols: conn.execute(text("ALTER TABLE prospects ADD COLUMN activity_id INTEGER NOT NULL DEFAULT 1"))
  seeds=[
   ("cime","CIME","active","fr",{"industries":["chaussures","friperies","petits commerces"],"cities":["Ouagadougou","Bobo-Dioulasso"]},json.loads(json.dumps(KNOWLEDGE["plans"],ensure_ascii=False)),["https://cime-vitrine.onrender.com/index.html","https://cime-vitrine.onrender.com/faq.html"],"CIME réunit produits et stocks, ventes, achats, dépenses, commandes et livraisons, notifications, équipe et rapports. Découverte gratuite. Basique 3 000 FCFA/mois (2 membres, 300 produits, 1 500 opérations/mois); Standard 7 500 FCFA/mois (5 membres, 1 000 produits, 5 000 opérations/mois); Complet 15 000 FCFA/mois (10 membres, produits et opérations illimités). Annuel : 12 mois au prix de 10 mensualités. Disponible sur Android et Windows.",10,"WhatsApp Business CIME","draft"),
   ("agriculture","Agriculture","draft","fr",{},[],[],"",10,"Non configuré","draft"),
   ("livestock","Élevage","draft","fr",{},[],[],"",10,"Non configuré","draft")]
  for key,name,status,lang,target,offers,sources,knowledge,limit,channel,mode in seeds:
   if conn.execute(text("SELECT id FROM activities WHERE key=:k"),{"k":key}).first() is None:
    conn.execute(text("INSERT INTO activities (key,name,status,language,target_profile,offers,source_urls,knowledge_text,daily_limit,channel_label,mode) VALUES (:k,:n,:s,:l,:t,:o,:u,:b,:d,:c,:m)"),{"k":key,"n":name,"s":status,"l":lang,"t":json.dumps(target,ensure_ascii=False),"o":json.dumps(offers,ensure_ascii=False),"u":json.dumps(sources,ensure_ascii=False),"b":knowledge,"d":limit,"c":channel,"m":mode})
  conn.execute(text("UPDATE prospects SET activity_id=1 WHERE activity_id IS NULL"))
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
 activity_id:int=1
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
def data(p): return {k:getattr(p,k) for k in ("id","activity_id","name","phone","business_type","city","source","consent_status","consent_evidence","pipeline_status","notes","created_at","updated_at")}
def activity_data(a):
 return {"id":a.id,"key":a.key,"name":a.name,"status":a.status,"language":a.language,"target_profile":json.loads(a.target_profile or "{}"),"offers":json.loads(a.offers or "[]"),"source_urls":json.loads(a.source_urls or "[]"),"knowledge_text":a.knowledge_text,"daily_limit":a.daily_limit,"channel_label":a.channel_label,"mode":a.mode,"updated_at":a.updated_at}
class ActivityIn(BaseModel):
 name:str=Field(min_length=2,max_length=120)
 key:str=Field(min_length=2,max_length=48,pattern="^[a-z0-9][a-z0-9_-]*$")
 status:str="draft"
 language:str="fr"
 target_profile:dict=Field(default_factory=dict)
 offers:list[dict]=Field(default_factory=list)
 source_urls:list[str]=Field(default_factory=list)
 knowledge_text:str=Field(default="",max_length=12000)
 daily_limit:int=Field(default=10,ge=0,le=1000)
 channel_label:str=Field(default="Non configuré",max_length=80)
 mode:str="draft"
class ActivityPatch(BaseModel):
 name:Optional[str]=None
 status:Optional[str]=None
 language:Optional[str]=None
 target_profile:Optional[dict]=None
 offers:Optional[list[dict]]=None
 source_urls:Optional[list[str]]=None
 knowledge_text:Optional[str]=None
 daily_limit:Optional[int]=Field(default=None,ge=0,le=1000)
 channel_label:Optional[str]=None
 mode:Optional[str]=None
def get_activity(d:Session,activity_id:int):
 a=d.get(Activity,activity_id)
 if not a: raise HTTPException(404,"Activité introuvable")
 return a
def contacts_created_today(d:Session,activity_id:int):
 start=datetime.now(timezone.utc).replace(hour=0,minute=0,second=0,microsecond=0)
 return d.scalar(select(func.count()).select_from(Prospect).where(
  Prospect.activity_id==activity_id,Prospect.created_at>=start)) or 0
@app.get("/api/activities")
def activities(_=Depends(admin),d:Session=Depends(dbdep)):
 return [activity_data(x) for x in d.scalars(select(Activity).order_by(Activity.id))]
@app.post("/api/activities")
def create_activity(x:ActivityIn,_=Depends(admin),d:Session=Depends(dbdep)):
 if x.status not in {"draft","active","paused"} or x.mode!="draft": raise HTTPException(422,"Le mode brouillon est le seul disponible au pilote.")
 if d.scalar(select(Activity).where(Activity.key==x.key)): raise HTTPException(409,"Cette clé d’activité existe déjà.")
 a=Activity(key=x.key,name=x.name,status=x.status,language=x.language,target_profile=json.dumps(x.target_profile,ensure_ascii=False),offers=json.dumps(x.offers,ensure_ascii=False),source_urls=json.dumps(x.source_urls,ensure_ascii=False),knowledge_text=x.knowledge_text,daily_limit=x.daily_limit,channel_label=x.channel_label,mode=x.mode)
 d.add(a);d.commit();d.refresh(a);return activity_data(a)
@app.patch("/api/activities/{activity_id}")
def update_activity(activity_id:int,x:ActivityPatch,_=Depends(admin),d:Session=Depends(dbdep)):
 a=get_activity(d,activity_id);v=x.model_dump(exclude_unset=True)
 if v.get("status",a.status) not in {"draft","active","paused"} or v.get("mode",a.mode)!="draft": raise HTTPException(422,"Le mode brouillon est le seul disponible au pilote.")
 for k,z in v.items(): setattr(a,k,json.dumps(z,ensure_ascii=False) if k in {"target_profile","offers","source_urls"} else z)
 a.updated_at=datetime.now(timezone.utc);d.commit();d.refresh(a);return activity_data(a)
@app.get("/health")
def health(): return {"status":"ok"}
@app.get("/api/ai/status")
def ai_status(_=Depends(admin)):
 model=os.getenv("AGENT_AI_MODEL","llama3.2:3b");base=os.getenv("OLLAMA_BASE_URL","http://127.0.0.1:11434").rstrip("/")
 try:
  with urllib.request.urlopen(base+"/api/tags",timeout=2) as response: tags=json.loads(response.read().decode()).get("models",[])
  available=any(x.get("name")==model or x.get("model")==model or x.get("name","").split(":")[0]==model.split(":")[0] for x in tags)
  return {"available":available,"model":model,"provider":"ollama-local"}
 except (urllib.error.URLError,TimeoutError,ValueError): return {"available":False,"model":model,"provider":"ollama-local"}
@app.get("/",response_class=HTMLResponse)
def home(_=Depends(admin)): return HTML
@app.get("/api/knowledge")
def knowledge(_=Depends(admin)): return KNOWLEDGE
@app.get("/api/summary")
def summary(activity_id:int=Query(1,ge=1),_=Depends(admin),d:Session=Depends(dbdep)):
 activity=get_activity(d,activity_id)
 c=lambda **kw:d.scalar(select(func.count()).select_from(Prospect).filter_by(activity_id=activity_id,**kw)) or 0
 created_today=contacts_created_today(d,activity_id)
 return {"activity_id":activity_id,"total":c(),"consent_granted":c(consent_status="granted"),"opted_out":c(consent_status="opted_out"),"qualified":c(pipeline_status="qualified"),"customers":c(pipeline_status="customer"),"created_today":created_today,"daily_limit":activity.daily_limit,"remaining_today":max(0,activity.daily_limit-created_today)}
@app.get("/api/prospects")
def listing(activity_id:int=Query(1,ge=1),q:str=Query("",max_length=120),_=Depends(admin),d:Session=Depends(dbdep)):
 get_activity(d,activity_id)
 s=select(Prospect).where(Prospect.activity_id==activity_id).order_by(Prospect.updated_at.desc()).limit(500)
 if q:
  x=f"%{q}%";s=select(Prospect).where(Prospect.activity_id==activity_id,Prospect.name.ilike(x)|Prospect.phone.ilike(x)|Prospect.city.ilike(x)|Prospect.business_type.ilike(x)).order_by(Prospect.updated_at.desc()).limit(500)
 return [data(p) for p in d.scalars(s)]
@app.post("/api/prospects")
def add(x:New,_=Depends(admin),d:Session=Depends(dbdep)):
 get_activity(d,x.activity_id)
 if x.consent_status not in CONSENT or x.pipeline_status not in STAGES:raise HTTPException(422,"Statut invalide")
 try:n=phone(x.phone)
 except ValueError as e:raise HTTPException(422,str(e))
 if d.scalar(select(Prospect).where(Prospect.activity_id==x.activity_id,Prospect.phone==n)):raise HTTPException(409,"Numéro déjà enregistré dans cette activité.")
 activity=get_activity(d,x.activity_id)
 if contacts_created_today(d,x.activity_id)>=activity.daily_limit:raise HTTPException(429,"Plafond quotidien atteint pour cette activité.")
 if x.consent_status=="granted" and not x.consent_evidence:raise HTTPException(422,"Une preuve de consentement est obligatoire.")
 p=Prospect(**x.model_dump(exclude={"phone"}),phone=n);d.add(p);d.commit();d.refresh(p);return {**data(p),"activity_id":p.activity_id}
@app.patch("/api/prospects/{pid}")
def edit(pid:int,x:Edit,activity_id:int=Query(...,ge=1),_=Depends(admin),d:Session=Depends(dbdep)):
 p=d.get(Prospect,pid)
 if not p or p.activity_id!=activity_id:raise HTTPException(404,"Prospect introuvable dans cette activité")
 v=x.model_dump(exclude_unset=True)
 if v.get("consent_status") not in (None,*CONSENT) or v.get("pipeline_status") not in (None,*STAGES):raise HTTPException(422,"Statut invalide")
 if v.get("consent_status",p.consent_status)=="granted" and not v.get("consent_evidence",p.consent_evidence):raise HTTPException(422,"Preuve de consentement obligatoire.")
 for k,z in v.items():setattr(p,k,z)
 p.updated_at=datetime.now(timezone.utc);d.commit();d.refresh(p);return data(p)
@app.post("/api/import/csv")
async def imp(activity_id:int=Query(1,ge=1),file:UploadFile=File(...),_=Depends(admin),d:Session=Depends(dbdep)):
 get_activity(d,activity_id)
 if not file.filename or not file.filename.lower().endswith(".csv"):raise HTTPException(415,"CSV attendu")
 raw=await file.read()
 if len(raw)>5000000:raise HTTPException(413,"5 Mo maximum")
 try:r=csv.DictReader(io.StringIO(raw.decode("utf-8-sig")))
 except UnicodeDecodeError:raise HTTPException(400,"CSV UTF-8 attendu")
 if not r.fieldnames or not {"name","phone"}.issubset(r.fieldnames):raise HTTPException(400,"Colonnes obligatoires : name, phone")
 a=b=c=limited=0
 daily_used=contacts_created_today(d,activity_id)
 for row in r:
  try:
   n=phone(row.get("phone",""))
   if d.scalar(select(Prospect).where(Prospect.activity_id==activity_id,Prospect.phone==n)):b+=1;continue
   if daily_used>=get_activity(d,activity_id).daily_limit:limited+=1;continue
   consent=(row.get("consent_status") or "unknown").strip().lower()
   if consent not in CONSENT:consent="unknown"
   evidence=(row.get("consent_evidence") or "").strip() or None
   if consent=="granted" and not evidence:consent="unknown"
   d.add(Prospect(activity_id=activity_id,name=(row.get("name") or "Sans nom")[:160],phone=n,business_type=row.get("business_type") or None,city=row.get("city") or None,source=row.get("source") or None,consent_status=consent,consent_evidence=evidence,notes=row.get("notes") or None));a+=1;daily_used+=1
  except ValueError:c+=1
 d.commit();return {"created":a,"duplicates":b,"invalid":c,"limit_reached":limited}
@app.get("/api/prospects/{pid}/draft")
def draft(pid:int,activity_id:int=Query(...,ge=1),_=Depends(admin),d:Session=Depends(dbdep)):
 p=d.get(Prospect,pid)
 if not p or p.activity_id!=activity_id:raise HTTPException(404,"Prospect introuvable dans cette activité")
 if p.consent_status=="opted_out":raise HTTPException(409,"Ce prospect a demandé à ne plus être contacté.")
 a=get_activity(d,p.activity_id)
 model=os.getenv("AGENT_AI_MODEL","llama3.2:3b");base=os.getenv("OLLAMA_BASE_URL","http://127.0.0.1:11434").rstrip("/")
 if not a.knowledge_text.strip():raise HTTPException(409,"Ajoutez les faits approuvés de cette activité avant de générer un brouillon.")
 prompt=("Rédige un brouillon WhatsApp commercial en français, bref, naturel et respectueux. "
  "Utilise uniquement les faits ci-dessous. N’invente aucun prix, avantage, disponibilité, promesse ou connaissance sur le destinataire. "
  "Présente l’expéditeur comme l’équipe de l’activité et termine par une question simple. Ne fournis pas de suivi.\\n"
  f"ACTIVITÉ: {a.name}\\nFAITS APPROUVÉS: {a.knowledge_text}\\nPROSPECT: commerce={p.name}; secteur={p.business_type or 'inconnu'}; ville={p.city or 'inconnue'}")
 payload=json.dumps({"model":model,"prompt":prompt,"stream":False,"options":{"temperature":0.3}}).encode()
 req=urllib.request.Request(base+"/api/generate",data=payload,headers={"Content-Type":"application/json"},method="POST")
 try:
  with urllib.request.urlopen(req,timeout=45) as response: answer=json.loads(response.read().decode()).get("response","").strip()
 except (urllib.error.URLError,TimeoutError) as exc:raise HTTPException(503,"IA locale indisponible. Démarrez Ollama et vérifiez le modèle configuré.") from exc
 if not answer:raise HTTPException(502,"Le modèle IA n’a pas produit de brouillon.")
 return {"activity_id":a.id,"activity_name":a.name,"phone":p.phone,"message":answer,"provider":"ollama-local","model":model,"send_enabled":False,"note":"Brouillon uniquement; l’envoi WhatsApp n’est pas connecté."}
HTML=(ROOT/"dashboard.html").read_text(encoding="utf-8")
