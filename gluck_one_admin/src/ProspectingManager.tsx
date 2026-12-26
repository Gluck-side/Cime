import { useEffect, useMemo, useState } from 'react';

type RequestApi = (path:string, init?:RequestInit)=>Promise<unknown>;
type ProspectingOffer = {name:string;monthly_price_fcfa:number|null;places:number|null;annual_months_charged:number|null};
type ProspectingActivity = {
  id:string; workspace_id:string; key:string; name:string; status:'draft'|'active'|'paused';
  language:string; target_profile:Record<string,string[]>; offers:Record<string,unknown>[];
  source_urls:string[]; knowledge_text:string; daily_new_limit:number; channel_label:string;
  role_labels:Record<string,string>; role_permissions:Record<string,string[]>;
};
type TeamMember = {id:string;user_id:string;role:string;status:string;full_name:string|null;phone_number:string|null;email:string|null;is_owner:boolean};
type TeamInvitation = {id:string;email:string|null;phone_number:string|null;role:string;status:string;expires_at:string};
type InviteResult = {token:string;email:string|null;role:string;expires_at:string;delivery:string};
const ROLE_KEYS=['admin','manager','seller','member'] as const;
type RoleKey=typeof ROLE_KEYS[number];
const ROLE_DEFAULTS:Record<RoleKey,string>={admin:'Administrateur de l’activité',manager:'Responsable commercial',seller:'Agent commercial',member:'Assistant administratif'};
const PERMISSIONS=[
  ['activity.read','Voir l’activité'],['leads.read_all','Voir tous les prospects'],
  ['leads.read_assigned','Voir ses prospects attribués'],['leads.create','Ajouter des prospects'],
  ['leads.update_all','Modifier tous les dossiers'],['leads.update_assigned','Modifier ses dossiers'],
  ['leads.assign','Attribuer les dossiers'],['leads.delete','Supprimer des dossiers'],
  ['reports.read','Voir les rapports complets'],['reports.read_assigned','Voir ses résultats'],
  ['settings.manage','Gérer la configuration'],['team.read','Voir l’équipe'],['team.manage','Gérer l’équipe'],
] as const;
const blank=(cimeTemplate=true)=>({key:cimeTemplate?'cime':'',name:cimeTemplate?'CIME':'',language:'fr',status:'draft' as 'draft'|'active'|'paused',
  industries:cimeTemplate?'Commerçants (chaussures, friperies, petits commerces)':'',cities:cimeTemplate?'Ouagadougou (phase 1), Bobo-Dioulasso (phase 2)':'',daily_new_limit:10,
  channel_label:cimeTemplate?'WhatsApp Business CIME · Sandbox en staging':'Non configuré',
  source_urls:cimeTemplate?'https://cime-vitrine.onrender.com':'',
  knowledge_text:cimeTemplate?'Marché de départ : Ouagadougou, puis Bobo-Dioulasso. Parcours : réponse positive → démonstration ou rendez-vous → installation → abonnement payé. Offre annuelle : 12 mois au prix de 10. Toute question non couverte est transmise à une personne.':'',
  offers:cimeTemplate?[
    {name:'Basic',monthly_price_fcfa:3000,places:2,annual_months_charged:10},
    {name:'Standard',monthly_price_fcfa:7500,places:5,annual_months_charged:10},
    {name:'Complet',monthly_price_fcfa:15000,places:10,annual_months_charged:10},
  ] as ProspectingOffer[]:[] as ProspectingOffer[],role_labels:{...ROLE_DEFAULTS},role_permissions:{
  admin:['activity.read','leads.read_all','leads.create','leads.update_all','leads.assign','leads.delete','reports.read','settings.manage','team.read','team.manage'],
  manager:['activity.read','leads.read_all','leads.create','leads.update_all','leads.assign','reports.read','team.read'],
  seller:['activity.read','leads.read_assigned','leads.create','leads.update_assigned','reports.read_assigned'],
  member:['activity.read','leads.read_assigned','leads.update_assigned'],
}});
function splitLines(value:string){return value.split(/\r?\n/).map(x=>x.trim()).filter(Boolean)}
function splitComma(value:string){return value.split(',').map(x=>x.trim()).filter(Boolean)}

export function ProspectingManager({request}: {request:RequestApi}) {
  const [activities,setActivities]=useState<ProspectingActivity[]>([]);
  const [selectedId,setSelectedId]=useState('');
  const [form,setForm]=useState(blank());
  const [members,setMembers]=useState<TeamMember[]>([]);
  const [invitations,setInvitations]=useState<TeamInvitation[]>([]);
  const [teamOpen,setTeamOpen]=useState(false);
  const [teamBusy,setTeamBusy]=useState(false);
  const [inviteEmail,setInviteEmail]=useState('');
  const [inviteRole,setInviteRole]=useState('seller');
  const [inviteResult,setInviteResult]=useState<InviteResult|null>(null);
  const [notice,setNotice]=useState('');
  const [busy,setBusy]=useState(false);
  const selected=useMemo(()=>activities.find(item=>item.id===selectedId)||null,[activities,selectedId]);

  async function load(preferId?:string) {
    const rows=await request('/admin/prospecting/activities') as ProspectingActivity[];
    setActivities(rows);
    const target=preferId||selectedId;
    const next=rows.find(item=>item.id===target)||rows[0];
    if(next)chooseActivity(next);
  }
  function chooseActivity(item:ProspectingActivity) {
    setSelectedId(item.id);
    const target=item.target_profile||{};
    const defaults=blank(false);
    setForm({key:item.key,name:item.name,language:item.language,status:item.status,
      industries:(target.industries||[]).join(', '),cities:(target.cities||[]).join(', '),
      daily_new_limit:item.daily_new_limit,channel_label:item.channel_label,
      source_urls:(item.source_urls||[]).join('\n'),knowledge_text:item.knowledge_text||'',
      offers:(item.offers||[]) as ProspectingOffer[],
      role_labels:{...defaults.role_labels,...item.role_labels},
      role_permissions:{...defaults.role_permissions,...item.role_permissions}});
  }
  useEffect(()=>{void load().catch(error=>setNotice(String(error)));},[]);

  async function save(event:React.FormEvent) {
    event.preventDefault();
    setBusy(true);setNotice('');
    const payload={name:form.name,status:form.status,language:form.language,
      target_profile:{industries:splitComma(form.industries),cities:splitComma(form.cities)},
      source_urls:splitLines(form.source_urls),knowledge_text:form.knowledge_text,
      offers:form.offers.filter(offer=>offer.name.trim()).map(offer=>({...offer,name:offer.name.trim()})),
      daily_new_limit:Number(form.daily_new_limit),channel_label:form.channel_label,
      role_labels:form.role_labels,role_permissions:form.role_permissions};
    try {
      if(selected) await request(`/admin/prospecting/activities/${selected.id}`,{method:'PATCH',body:JSON.stringify(payload)});
      else {
        const created=await request('/admin/prospecting/activities',{method:'POST',body:JSON.stringify({
          key:form.key,name:form.name,language:form.language,target_profile:payload.target_profile,
          source_urls:payload.source_urls,knowledge_text:form.knowledge_text,offers:payload.offers,
          daily_new_limit:Number(form.daily_new_limit),channel_label:form.channel_label,
          role_labels:form.role_labels,role_permissions:form.role_permissions,
        })}) as ProspectingActivity;
        await load(created.id);
        setNotice('Espace créé en mode brouillon.');
        return;
      }
      await load(selected?.id);setNotice('Configuration enregistrée.');
    } catch(error) {setNotice(String(error));}
    finally {setBusy(false);}
  }
  async function openTeam() {
    if(!selected)return;
    setTeamOpen(true);setTeamBusy(true);setInviteResult(null);setNotice('');
    try {
      const [people,invites]=await Promise.all([
        request(`/workspaces/${selected.workspace_id}/members`) as Promise<TeamMember[]>,
        request(`/workspaces/${selected.workspace_id}/invitations`) as Promise<TeamInvitation[]>,
      ]);
      setMembers(people);setInvitations(invites);
    } catch(error) {setNotice(String(error));}
    finally {setTeamBusy(false);}
  }
  async function invite(event:React.FormEvent) {
    event.preventDefault();if(!selected)return;
    setTeamBusy(true);setInviteResult(null);setNotice('');
    try {
      const result=await request(`/workspaces/${selected.workspace_id}/invitations`,{
        method:'POST',body:JSON.stringify({email:inviteEmail.trim().toLowerCase(),role:inviteRole,expires_in_hours:168}),
      }) as InviteResult;
      setInviteResult(result);setInviteEmail('');
      const invites=await request(`/workspaces/${selected.workspace_id}/invitations`) as TeamInvitation[];
      setInvitations(invites);
    } catch(error) {setNotice(String(error));}
    finally {setTeamBusy(false);}
  }
  async function updateMember(member:TeamMember,role:string) {
    if(!selected)return;
    setTeamBusy(true);
    try {
      await request(`/workspaces/${selected.workspace_id}/members/${member.id}`,{method:'PATCH',body:JSON.stringify({role})});
      setMembers(await request(`/workspaces/${selected.workspace_id}/members`) as TeamMember[]);
    } catch(error) {setNotice(String(error));}
    finally {setTeamBusy(false);}
  }
  async function removeMember(member:TeamMember) {
    if(!selected||!window.confirm(`Retirer ${member.full_name||member.email||member.phone_number||'ce membre'} de ${selected.name} ?`))return;
    setTeamBusy(true);
    try {
      await request(`/workspaces/${selected.workspace_id}/members/${member.id}`,{method:'DELETE'});
      setMembers(await request(`/workspaces/${selected.workspace_id}/members`) as TeamMember[]);
    } catch(error) {setNotice(String(error));}
    finally {setTeamBusy(false);}
  }
  async function revokeInvitation(invitation:TeamInvitation) {
    if(!selected)return;
    setTeamBusy(true);
    try {
      await request(`/workspaces/${selected.workspace_id}/invitations/${invitation.id}`,{method:'DELETE'});
      setInvitations(await request(`/workspaces/${selected.workspace_id}/invitations`) as TeamInvitation[]);
    } catch(error) {setNotice(String(error));}
    finally {setTeamBusy(false);}
  }
  async function copyCode() {
    if(!inviteResult)return;
    try {await navigator.clipboard.writeText(inviteResult.token);setNotice('Code d’invitation copié.');}
    catch {setNotice('Sélectionne puis copie le code affiché.');}
  }
  function updatePermission(role:RoleKey,permission:string,enabled:boolean) {
    const current=form.role_permissions[role]||[];
    const next=enabled?[...new Set([...current,permission])]:current.filter(item=>item!==permission);
    setForm(value=>({...value,role_permissions:{...value.role_permissions,[role]:next}}));
  }
  function updateOffer(index:number,patch:Partial<ProspectingOffer>) {
    setForm(value=>({...value,offers:value.offers.map((offer,position)=>position===index?({...offer,...patch}):offer)}));
  }

  return <>
    {notice&&<div className="notice" role="status">{notice}<button onClick={()=>setNotice('')}>×</button></div>}
    <section className="panel">
      <div className="section-heading"><div><span className="eyebrow">ESPACES ISOLÉS</span><h2>Activités de prospection</h2></div>
        <button className="quiet" type="button" onClick={()=>{setSelectedId('');setForm(blank(false));setNotice('');}}>Nouvelle activité</button></div>
      <label>Activité<select value={selectedId} onChange={event=>{const item=activities.find(row=>row.id===event.target.value);if(item)chooseActivity(item);else{setSelectedId('');setForm(blank(false));}}}>
        <option value="">Créer une activité…</option>{activities.map(item=><option key={item.id} value={item.id}>{item.name} · {item.status}</option>)}
      </select></label>
      <form className="prospecting-config" onSubmit={save}>
        {!selected&&<label>Clé unique<input value={form.key} pattern="[a-z0-9][a-z0-9_-]{1,47}" required placeholder="cime, agriculture, elevage" onChange={event=>setForm(value=>({...value,key:event.target.value}))}/></label>}
        <label>Nom de l’activité<input value={form.name} required maxLength={120} onChange={event=>setForm(value=>({...value,name:event.target.value}))}/></label>
        {selected&&<label>État<select value={form.status} onChange={event=>setForm(value=>({...value,status:event.target.value as ProspectingActivity['status']}))}><option value="draft">Brouillon</option><option value="active">Actif</option><option value="paused">En pause</option></select></label>}
        <label>Langue<input value={form.language} maxLength={24} onChange={event=>setForm(value=>({...value,language:event.target.value}))}/></label>
        <label>Secteurs ou cibles<input value={form.industries} onChange={event=>setForm(value=>({...value,industries:event.target.value}))}/></label>
        <label>Villes<input value={form.cities} onChange={event=>setForm(value=>({...value,cities:event.target.value}))}/></label>
        <div className="full-span"><div className="section-heading"><div><span className="eyebrow">OFFRES PROPRES À CETTE ACTIVITÉ</span><h3>Produits et tarifs</h3></div><button type="button" className="quiet" onClick={()=>setForm(value=>({...value,offers:[...value.offers,{name:'',monthly_price_fcfa:null,places:null,annual_months_charged:null}]}))}>Ajouter une offre</button></div>
          {form.offers.map((offer,index)=><div className="prospect-offer-row" key={`${index}-${offer.name}`}><label>Nom<input value={offer.name} onChange={event=>updateOffer(index,{name:event.target.value})}/></label><label>Prix mensuel (FCFA)<input type="number" min="0" value={offer.monthly_price_fcfa??''} onChange={event=>updateOffer(index,{monthly_price_fcfa:event.target.value===''?null:Number(event.target.value)})}/></label><label>Places / capacité<input type="number" min="0" value={offer.places??''} onChange={event=>updateOffer(index,{places:event.target.value===''?null:Number(event.target.value)})}/></label><label>Mois facturés sur 12<input type="number" min="1" max="12" value={offer.annual_months_charged??''} onChange={event=>updateOffer(index,{annual_months_charged:event.target.value===''?null:Number(event.target.value)})}/></label><button type="button" className="small secondary" onClick={()=>setForm(value=>({...value,offers:value.offers.filter((_,position)=>position!==index)}))}>Retirer</button></div>)}
          {!form.offers.length&&<p className="muted">Aucune offre définie pour cette activité.</p>}
        </div>
        <label>Plafond de nouveaux prospects par jour<input type="number" min="0" max="1000" value={form.daily_new_limit} onChange={event=>setForm(value=>({...value,daily_new_limit:Number(event.target.value)}))}/></label>
        <label>Canal prévu<input value={form.channel_label} maxLength={80} onChange={event=>setForm(value=>({...value,channel_label:event.target.value}))}/></label>
        <label>Sources officielles, une URL par ligne<textarea value={form.source_urls} rows={3} onChange={event=>setForm(value=>({...value,source_urls:event.target.value}))}/></label>
        <label className="full-span">Faits et offres validés pour cette activité<textarea value={form.knowledge_text} maxLength={12000} rows={6} onChange={event=>setForm(value=>({...value,knowledge_text:event.target.value}))}/></label>
        <div className="full-span"><span className="eyebrow">RÔLES ET DROITS PROPRES À CETTE ACTIVITÉ</span><div className="prospect-role-grid">
      {ROLE_KEYS.map(role=><fieldset key={role}><legend>{role}</legend><label>Nom affiché<input value={form.role_labels[role]||''} maxLength={80} onChange={event=>setForm(value=>({...value,role_labels:{...value.role_labels,[role]:event.target.value}}))}/></label>
            {PERMISSIONS.map(([permission,label])=><label className="permission-option" key={permission}><input type="checkbox" checked={(form.role_permissions[role]||[]).includes(permission)} onChange={event=>updatePermission(role,permission,event.target.checked)}/><span>{label}</span></label>)}
          </fieldset>)}
        </div></div>
        <div className="row"><button disabled={busy}>{busy?'Enregistrement…':selected?'Enregistrer l’activité':'Créer l’espace en brouillon'}</button>{selected&&<button className="quiet" type="button" onClick={()=>void openTeam()}>Gérer l’équipe</button>}</div>
      </form>
    </section>
    {teamOpen&&selected&&<div className="modal-backdrop" role="presentation" onClick={event=>{if(event.target===event.currentTarget)setTeamOpen(false);}}><section className="modal prospect-team-modal" role="dialog" aria-modal="true" aria-labelledby="prospect-team-title">
      <button className="modal-close" aria-label="Fermer" onClick={()=>setTeamOpen(false)}>×</button><span className="eyebrow">INVITATIONS CIME EXISTANTES</span><h2 id="prospect-team-title">Équipe · {selected.name}</h2>
      <p>Les membres et les codes passent par la gestion d’équipe CIME. Le code est généré ici; transmets-le au destinataire par e-mail.</p>
      <form className="prospect-invite-form" onSubmit={invite}><label>E-mail du membre<input type="email" required value={inviteEmail} onChange={event=>setInviteEmail(event.target.value)}/></label><label>Rôle<select value={inviteRole} onChange={event=>setInviteRole(event.target.value)}>{ROLE_KEYS.map(role=><option value={role} key={role}>{form.role_labels[role]||ROLE_DEFAULTS[role]}</option>)}</select></label><button disabled={teamBusy}>Créer l’invitation</button></form>
      {inviteResult&&<div className="notice"><strong>Code à transmettre à {inviteResult.email}</strong><div className="row"><input readOnly value={inviteResult.token}/><button type="button" onClick={()=>void copyCode()}>Copier le code</button></div><small>Valable jusqu’au {new Date(inviteResult.expires_at).toLocaleString('fr-FR')} · le destinataire devra l’accepter dans CIME.</small></div>}
      {teamBusy?<p role="status">Chargement de l’équipe…</p>:<><h3>Membres</h3><div className="table-wrap"><table><thead><tr><th>Membre</th><th>Rôle</th><th>État</th><th></th></tr></thead><tbody>{members.map(member=><tr key={member.id}><td>{member.full_name||member.email||member.phone_number||member.user_id}</td><td><select value={member.role} disabled={member.is_owner} onChange={event=>void updateMember(member,event.target.value)}>{ROLE_KEYS.map(role=><option value={role} key={role}>{form.role_labels[role]||ROLE_DEFAULTS[role]}</option>)}</select></td><td>{member.status}</td><td>{!member.is_owner&&<button className="small secondary" onClick={()=>void removeMember(member)}>Retirer</button>}</td></tr>)}</tbody></table>{!members.length&&<p className="muted">Aucun membre ajouté pour le moment.</p>}</div>
        <h3>Invitations</h3><div className="table-wrap"><table><thead><tr><th>Adresse</th><th>Rôle</th><th>État</th><th>Expiration</th><th></th></tr></thead><tbody>{invitations.map(item=><tr key={item.id}><td>{item.email||item.phone_number}</td><td>{form.role_labels[item.role as RoleKey]||ROLE_DEFAULTS[item.role as RoleKey]||item.role}</td><td>{item.status}</td><td>{new Date(item.expires_at).toLocaleDateString('fr-FR')}</td><td>{item.status==='pending'&&<button className="small secondary" onClick={()=>void revokeInvitation(item)}>Révoquer</button>}</td></tr>)}</tbody></table>{!invitations.length&&<p className="muted">Aucune invitation.</p>}</div></>}
    </section></div>}
  </>;
}
