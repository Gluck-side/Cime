import { useEffect, useMemo, useState } from 'react';

type RequestApi=(path:string,init?:RequestInit)=>Promise<unknown>;
type Activity={id:string;workspace_id:string;name:string;status:'draft'|'active'|'paused';mode:'draft'|'limited';role:string;profile_id:string;daily_new_limit:number;permissions:string[];role_labels:Record<string,string>;offers:Record<string,unknown>[];knowledge_text:string};
type Lead={id:string;name:string;phone:string;business_type:string|null;city:string|null;source:string|null;source_url:string|null;contact_status:'unknown'|'granted'|'opted_out';contact_evidence:string|null;pipeline_status:string;assigned_to:string|null;notes:string|null;updated_at:string};
type Summary={total:number;qualified:number;appointments:number;customers:number;opted_out:number;created_today:number;daily_new_limit:number;remaining_today:number|null};
const PIPELINE:[string,string][]=[['new','Nouveau'],['to_qualify','À qualifier'],['qualified','Qualifié'],['appointment','Rendez-vous'],['installed','Installé'],['customer','Client'],['not_interested','Pas intéressé']];

export function ProspectingWorkspace({request,signOut}:{request:RequestApi;signOut:()=>void}) {
  const [activities,setActivities]=useState<Activity[]>([]);
  const [activityId,setActivityId]=useState('');
  const [leads,setLeads]=useState<Lead[]>([]);
  const [summary,setSummary]=useState<Summary|null>(null);
  const [query,setQuery]=useState('');
  const [notice,setNotice]=useState('');
  const [busy,setBusy]=useState(false);
  const [adding,setAdding]=useState(false);
  const [draft,setDraft]=useState({name:'',phone:'',business_type:'',city:'Ouagadougou',source:'',source_url:'',contact_status:'unknown' as 'unknown'|'granted',contact_evidence:'',notes:''});
  const activity=useMemo(()=>activities.find(item=>item.id===activityId)||null,[activities,activityId]);
  const canReport=Boolean(activity?.permissions.some(item=>item==='reports.read'||item==='reports.read_assigned'));

  async function loadActivities(preferredId?:string) {
    const rows=await request('/prospecting/activities') as Activity[];
    setActivities(rows);
    const next=rows.find(item=>item.id===(preferredId||activityId))||rows[0];
    if(next)setActivityId(next.id);else{setActivityId('');setLeads([]);setSummary(null);}
    return next;
  }
  async function loadActivity(id=activityId,search=query) {
    const current=activities.find(item=>item.id===id);
    if(!current)return;
    setBusy(true);setNotice('');
    try {
      const params=new URLSearchParams({limit:'250'});
      if(search.trim())params.set('q',search.trim());
      const jobs:[Promise<unknown>,Promise<unknown>?]=[
        request(`/prospecting/activities/${id}/leads?${params.toString()}`),
        current.permissions.some(item=>item==='reports.read'||item==='reports.read_assigned')
          ?request(`/prospecting/activities/${id}/summary`):undefined,
      ];
      const results=await Promise.all(jobs);
      setLeads(results[0] as Lead[]);
      setSummary(results[1] as Summary|null);
    } catch(error) {setNotice(String(error));}
    finally {setBusy(false);}
  }
  useEffect(()=>{void loadActivities().catch(error=>setNotice(String(error)));},[]);
  useEffect(()=>{if(activityId)void loadActivity(activityId,query);},[activityId]);

  async function createLead(event:React.FormEvent) {
    event.preventDefault();if(!activity)return;
    setBusy(true);setNotice('');
    try {
      await request('/prospecting/leads',{method:'POST',body:JSON.stringify({activity_id:activity.id,...draft})});
      setDraft({name:'',phone:'',business_type:'',city:'Ouagadougou',source:'',source_url:'',contact_status:'unknown',contact_evidence:'',notes:''});
      setAdding(false);await loadActivity(activity.id,query);setNotice('Prospect ajouté au CRM de cette activité.');
    } catch(error) {setNotice(String(error));}
    finally {setBusy(false);}
  }
  async function updateLead(lead:Lead,patch:Partial<Lead>) {
    setNotice('');
    try {
      if(patch.contact_status==='granted'&&!lead.contact_evidence) {
        const evidence=window.prompt('Indique la preuve de l’accord du contact :');
        if(!evidence?.trim())return;
        patch={...patch,contact_evidence:evidence.trim()};
      }
      await request(`/prospecting/leads/${lead.id}`,{method:'PATCH',body:JSON.stringify(patch)});
      await loadActivity(activityId,query);
    } catch(error) {setNotice(String(error));}
  }
  async function search(event:React.FormEvent) {event.preventDefault();await loadActivity(activityId,query);}

  return <div className="prospect-agent-layout">
    <header className="prospect-agent-header"><div><span className="eyebrow">ESPACE COMMERCIAL CIME</span><h1>Prospection</h1><p>Chaque activité et chaque dossier restent limités aux droits de votre compte.</p></div><button className="quiet" onClick={signOut}>Déconnexion</button></header>
    {notice&&<div className="notice" role="status">{notice}<button onClick={()=>setNotice('')}>×</button></div>}
    {!activities.length?<section className="panel"><h2>Aucune activité accessible</h2><p>Un administrateur doit vous inviter dans un espace de prospection CIME.</p></section>:<>
      <section className="panel"><label>Mon activité<select value={activityId} onChange={event=>setActivityId(event.target.value)}>{activities.map(item=><option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
        {activity&&<p className="muted">{activity.role_labels[activity.role]||activity.role} · {activity.status==='draft'?'configuration en brouillon':activity.status==='paused'?'activité en pause':'activité active'} · autonomie {activity.mode==='draft'?'brouillon avec validation humaine':'limitée'} · plafond {activity.daily_new_limit} nouveaux prospects par jour</p>}
      </section>
      {summary&&<section className="prospect-agent-metrics"><article><span>Dossiers visibles</span><strong>{summary.total}</strong></article><article><span>Qualifiés</span><strong>{summary.qualified}</strong></article><article><span>Rendez-vous</span><strong>{summary.appointments}</strong></article><article><span>Clients / installations</span><strong>{summary.customers}</strong></article><article><span>Refus / désinscriptions</span><strong>{summary.opted_out}</strong></article><article><span>Prospects ajoutés aujourd’hui</span><strong>{summary.remaining_today===null?summary.created_today:`${summary.created_today} / ${summary.daily_new_limit}`}</strong></article></section>}
      <section className="panel"><div className="section-heading"><div><span className="eyebrow">DOSSIERS DE CETTE ACTIVITÉ</span><h2>Prospects</h2></div>{activity?.permissions.includes('leads.create')&&<button onClick={()=>setAdding(value=>!value)}>{adding?'Fermer':'Ajouter un prospect'}</button>}</div>
        <p className="muted">La connexion WhatsApp n’est pas activée ici. Cette page enregistre les dossiers et les étapes commerciales; elle n’envoie aucun message.</p>
        {adding&&<form className="prospect-lead-form" onSubmit={createLead}><label>Commerce<input required maxLength={160} value={draft.name} onChange={event=>setDraft(value=>({...value,name:event.target.value}))}/></label><label>Téléphone<input required type="tel" inputMode="tel" placeholder="8 chiffres ou +226…" value={draft.phone} onChange={event=>setDraft(value=>({...value,phone:event.target.value}))}/></label><label>Type de commerce<input maxLength={100} value={draft.business_type} onChange={event=>setDraft(value=>({...value,business_type:event.target.value}))}/></label><label>Ville<input maxLength={100} value={draft.city} onChange={event=>setDraft(value=>({...value,city:event.target.value}))}/></label><label>Source<input maxLength={300} placeholder="Ex. Google Maps" value={draft.source} onChange={event=>setDraft(value=>({...value,source:event.target.value}))}/></label><label>Lien de la fiche<input type="url" maxLength={1000} value={draft.source_url} onChange={event=>setDraft(value=>({...value,source_url:event.target.value}))}/></label><label>Contact autorisé<select value={draft.contact_status} onChange={event=>setDraft(value=>({...value,contact_status:event.target.value as 'unknown'|'granted'}))}><option value="unknown">À vérifier / non documenté</option><option value="granted">Accord documenté</option></select></label>{draft.contact_status==='granted'&&<label>Preuve de l’accord<input required maxLength={2000} value={draft.contact_evidence} onChange={event=>setDraft(value=>({...value,contact_evidence:event.target.value}))}/></label>}<label className="full-span">Notes<textarea maxLength={4000} rows={3} value={draft.notes} onChange={event=>setDraft(value=>({...value,notes:event.target.value}))}/></label><button disabled={busy}>{busy?'Enregistrement…':'Enregistrer le dossier'}</button></form>}
        <form className="prospect-search" onSubmit={search}><label>Rechercher un commerce ou un numéro<input value={query} onChange={event=>setQuery(event.target.value)}/></label><button className="quiet" disabled={busy}>Rechercher</button><button type="button" className="quiet" disabled={busy} onClick={()=>void loadActivity(activityId,query)}>Actualiser</button></form>
        {busy?<p role="status">Chargement…</p>:<div className="table-wrap"><table><thead><tr><th>Commerce</th><th>Contact / source</th><th>Étape</th><th>Accord</th></tr></thead><tbody>{leads.map(lead=>{const canUpdate=Boolean(activity?.permissions.includes('leads.update_all')||(activity?.permissions.includes('leads.update_assigned')&&lead.assigned_to===activity?.profile_id));return <tr key={lead.id}><td><strong>{lead.name}</strong><br/><small>{[lead.business_type,lead.city].filter(Boolean).join(' · ')||'—'}</small></td><td>{lead.phone}<br/><small>{lead.source||'Source non renseignée'}{lead.source_url&&<> · <a href={lead.source_url} target="_blank" rel="noreferrer">ouvrir</a></>}</small></td><td>{canUpdate?<select value={lead.pipeline_status} onChange={event=>void updateLead(lead,{pipeline_status:event.target.value})}>{PIPELINE.map(([value,label])=><option key={value} value={value}>{label}</option>)}</select>:PIPELINE.find(([value])=>value===lead.pipeline_status)?.[1]||lead.pipeline_status}</td><td><select value={lead.contact_status} disabled={!canUpdate} onChange={event=>void updateLead(lead,{contact_status:event.target.value as Lead['contact_status']})}><option value="unknown">À vérifier</option><option value="granted">Accord documenté</option><option value="opted_out">Refus / opt-out</option></select></td></tr>;})}</tbody></table>{!leads.length&&<p className="muted">Aucun dossier visible pour les filtres et les droits de cette activité.</p>}</div>}
      </section>
      {activity?.knowledge_text&&<details className="panel"><summary>Informations validées pour présenter cette activité</summary><p>{activity.knowledge_text}</p>{activity.offers.map((offer,index)=><p key={index}>{String(offer.name||'Offre')} · {offer.monthly_price_fcfa===undefined?'prix à renseigner':`${Number(offer.monthly_price_fcfa).toLocaleString('fr-FR')} FCFA / mois`}{offer.places===undefined?'':` · ${offer.places} places`}</p>)}</details>}
      {!canReport&&<p className="muted">Les rapports globaux ne sont pas disponibles pour ce rôle. La liste respecte vos dossiers attribués.</p>}
    </>}
  </div>;
}
