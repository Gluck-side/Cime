import React, { useEffect, useMemo, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { createClient, type Session } from '@supabase/supabase-js';
import './style.css';

const env = import.meta.env;
const apiBase = (env.VITE_API_BASE_URL || '').replace(/\/$/, '');
const configured = Boolean(env.VITE_SUPABASE_URL && env.VITE_SUPABASE_ANON_KEY && apiBase);
const supabase = configured ? createClient(env.VITE_SUPABASE_URL, env.VITE_SUPABASE_ANON_KEY) : null;

type Plan = {code:string;label:string;monthly_price:number;max_products:number;max_operations_month:number;max_open_credits:number;history_days:number;voice_minutes:number;features:Record<string,boolean>;active:boolean};
type Overview = {users_total:number;subscriptions_active:number;verified_payments_fcfa:number};
type User = {id:string;phone_number:string;full_name:string|null;role:string;created_at:string};
type Payment = {id:string;user_id:string;full_name:string|null;phone_number:string|null;amount:number;payment_method:string;reference:string;plan_code:string|null;months:number;status:string;created_at:string};
type Feature = {id:string;description:string;technical_status:string;status_message:string;plan_access:Record<string,boolean>};
type Subscription = {id:string;user_id:string;full_name:string|null;phone_number:string|null;plan_code:string;status:string;started_at:string;expires_at:string;grace_days:number;created_at:string};
type AuditEntry = {id:string;actor_id:string|null;actor_name:string|null;action:string;target_id:string;justification:string;created_at:string};
type Integration = {id:string;name:string;configured:boolean;status:string;configuration_source:string|null;test_available:boolean;details:string;environment?:string};
type Health = {status:string;version:string;checked_at:string;services:{backend:{status:string;checked_at:string};database:{status:string;checked_at:string}}};
type CheckResult = {service:string;status:string;checked_at:string;message:string};
type Tab = 'overview'|'integrations'|'subscriptions'|'plans'|'users'|'payments'|'audit';

class ApiError extends Error {
  status: number;
  constructor(message: string, status: number) { super(message); this.status = status; }
}

function App() {
  const [session, setSession] = useState<Session|null>(null);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [overview, setOverview] = useState<Overview|null>(null);
  const [health, setHealth] = useState<Health|null>(null);
  const [plans, setPlans] = useState<Plan[]>([]);
  const [features, setFeatures] = useState<Feature[]>([]);
  const [graceDays, setGraceDays] = useState<number|null>(null);
  const [users, setUsers] = useState<User[]>([]);
  const [payments, setPayments] = useState<Payment[]>([]);
  const [subscriptions, setSubscriptions] = useState<Subscription[]>([]);
  const [audit, setAudit] = useState<AuditEntry[]>([]);
  const [integrations, setIntegrations] = useState<Integration[]>([]);
  const [checks, setChecks] = useState<Record<string,CheckResult>>({});
  const [tab, setTab] = useState<Tab>('overview');
  const [notice, setNotice] = useState('');
  const [busy, setBusy] = useState(false);
  const [checking, setChecking] = useState('');
  const [accessDenied, setAccessDenied] = useState(false);
  const [activationUser, setActivationUser] = useState<User|null>(null);
  const [planCode, setPlanCode] = useState('basic');
  const [months, setMonths] = useState(1);
  const [amount, setAmount] = useState(3000);
  const [reference, setReference] = useState('');
  const [justification, setJustification] = useState('');
  const [reviewPayment, setReviewPayment] = useState<Payment|null>(null);
  const [reviewDecision, setReviewDecision] = useState<'approve'|'reject'|null>(null);
  const [reviewJustification, setReviewJustification] = useState('');
  const token = session?.access_token;

  async function request<T>(path:string, init:RequestInit={}):Promise<T> {
    const response = await fetch(`${apiBase}/api/v1${path}`, {
      ...init,
      headers: {'Content-Type':'application/json', Authorization:`Bearer ${token}`, ...init.headers},
    });
    if (!response.ok) {
      const body = await response.json().catch(() => null);
      const detail = body?.detail;
      const message = typeof detail === 'string' ? detail : detail?.message || `Erreur API ${response.status}`;
      throw new ApiError(message, response.status);
    }
    return response.json() as Promise<T>;
  }

  async function refresh() {
    if (!token) return;
    setBusy(true);
    setNotice('');
    setChecks({});
    const results = await Promise.allSettled([
      request<Overview>('/admin/overview'), request<Health>('/admin/health'),
      request<{services:Integration[]}>('/admin/integrations'), request<Plan[]>('/admin/plans'),
      request<User[]>('/admin/users'), request<Payment[]>('/admin/payments'),
      request<Subscription[]>('/admin/subscriptions'), request<AuditEntry[]>('/admin/audit-log'),
      request<Feature[]>('/admin/feature-registry'), request<{grace_days:number}>('/admin/subscription-settings'),
    ]);
    const expired = results.some(result => result.status === 'rejected' && result.reason instanceof ApiError && result.reason.status === 401);
    if (expired) {
      setNotice('La session a expiré ou a été révoquée. Reconnectez-vous.');
      setBusy(false);
      await supabase?.auth.signOut({scope:'local'});
      return;
    }
    const denied = results.some(result => result.status === 'rejected' && result.reason instanceof ApiError && result.reason.status === 403);
    if (denied) {
      setAccessDenied(true);
      setNotice('Ce compte authentifié ne possède pas un rôle administrateur.');
      setBusy(false);
      return;
    }
    setAccessDenied(false);
    const errors: string[] = [];
    const apply = <T,>(index:number, setter:(value:T)=>void, label:string) => {
      const result = results[index];
      if (result.status === 'fulfilled') setter(result.value as T);
      else errors.push(`${label}: ${String(result.reason)}`);
    };
    apply(0,setOverview,'Vue générale');
    apply(1,setHealth,'Santé');
    apply(2,(value:{services:Integration[]})=>setIntegrations(value.services),'Intégrations');
    apply(3,setPlans,'Formules');
    apply(4,setUsers,'Utilisateurs');
    apply(5,setPayments,'Paiements');
    apply(6,setSubscriptions,'Abonnements');
    apply(7,setAudit,'Journal');
    apply(8,setFeatures,'Registre des fonctionnalités');
    apply(9,(value:{grace_days:number})=>setGraceDays(value.grace_days),'Période de grâce');
    if (errors.length) setNotice(`Certaines données ne sont pas disponibles. ${errors.join(' · ')}`);
    setBusy(false);
  }

  useEffect(() => {
    if (!supabase) return;
    let active = true;
    supabase.auth.getSession().then(({data}) => { if (active) setSession(data.session); });
    const {data:{subscription}} = supabase.auth.onAuthStateChange((_event,current) => setSession(current));
    return () => { active = false; subscription.unsubscribe(); };
  },[]);
  useEffect(() => { void refresh(); },[token]);

  async function login(event:React.FormEvent) {
    event.preventDefault();
    if (!supabase) return;
    setBusy(true); setNotice('');
    const {error} = await supabase.auth.signInWithPassword({email,password});
    if (error) setNotice(error.message);
    setPassword(''); setBusy(false);
  }
  async function savePlan(plan:Plan) {
    try {
      await request(`/admin/plans/${plan.code}`,{method:'PUT',body:JSON.stringify(plan)});
      setNotice(`Formule ${plan.label} enregistrée.`); await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  async function checkService(service:string) {
    setChecking(service); setNotice('');
    setChecks(previous=>{const next={...previous};delete next[service];return next;});
    try {
      const result = await request<CheckResult>(`/admin/integrations/${service}/check`,{method:'POST'});
      setChecks(previous=>({...previous,[service]:result}));
      setNotice(result.message);
    } catch(error) { setNotice(String(error)); }
    finally { setChecking(''); }
  }
  async function activateSubscription(event:React.FormEvent) {
    event.preventDefault();
    if (!activationUser) return;
    const selectedPlan = plans.find(plan=>plan.code===planCode);
    const minimum = (selectedPlan?.monthly_price || 0) * months;
    if (!window.confirm(`Confirmer l’activation de ${selectedPlan?.label || planCode} pour ${months} mois au compte ${activationUser.full_name || activationUser.phone_number} ?`)) return;
    try {
      await request('/admin/subscriptions/activate',{method:'POST',body:JSON.stringify({
        user_id:activationUser.id,plan_code:planCode,payment_amount:amount,months,
        payment_method:'manual',reference,justification,
      })});
      setNotice(`Abonnement enregistré. Vérifiez la référence de paiement ${reference}.`);
      setActivationUser(null); setReference(''); setJustification(''); await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  async function resetPin(user:User) {
    if (!window.confirm(`Réinitialiser le PIN de ${user.full_name||user.phone_number} ? Le PIN temporaire ne sera affiché qu’une fois.`)) return;
    try {
      const result=await request<{temporary_pin:string}>('/admin/users/'+user.id+'/reset-pin',{method:'POST'});
      setNotice(`PIN temporaire (à transmettre par un canal privé) : ${result.temporary_pin}`);
    } catch(error) { setNotice(String(error)); }
  }
  async function decidePayment(event:React.FormEvent) {
    event.preventDefault();
    if (!reviewPayment || !reviewDecision) return;
    const action=reviewDecision==='approve'?'approuver et activer l’abonnement':'refuser la demande';
    if (!window.confirm(`Confirmer : ${action} ${reviewPayment.reference} ? Vérifiez le paiement externe avant approbation.`)) return;
    try {
      await request(`/admin/payments/${reviewPayment.id}/${reviewDecision}`,{
        method:'POST',body:JSON.stringify({justification:reviewJustification}),
      });
      setNotice(`Demande ${reviewDecision==='approve'?'approuvée':'refusée'}; action inscrite au journal.`);
      setReviewPayment(null);setReviewDecision(null);setReviewJustification('');await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  const sessionExpiry = useMemo(()=>session?.expires_at ? new Date(session.expires_at*1000).toLocaleString('fr-FR') : '—',[session]);

  if (!configured) return <main className="setup"><h1>GLUCK ONE <b>ADMIN</b></h1><p>Configurez l’URL Supabase, la clé publique et l’URL API dans le fichier local <code>.env</code>, puis redémarrez l’interface.</p><p>Aucune clé secrète ne doit être placée dans le frontend.</p></main>;
  if (!session || accessDenied) return <main className="login"><section className="login-card">
    <img className="brand-mark" src="/brand_symbol.png" alt="Logo GLUCK ONE"/><h1>GLUCK ONE <b>ADMIN</b></h1>
    <p>{accessDenied?'Accès refusé : rôle administrateur requis.':'Console d’administration sécurisée'}</p>
    {accessDenied ? <button onClick={()=>{void supabase!.auth.signOut();setAccessDenied(false);}}>Changer de compte</button> : <form onSubmit={login}>
      <label>Adresse e-mail<input type="email" autoComplete="username" value={email} onChange={e=>setEmail(e.target.value)} required/></label>
      <label>Mot de passe<input type="password" autoComplete="current-password" value={password} onChange={e=>setPassword(e.target.value)} required/></label>
      <button disabled={busy}>{busy?'Connexion…':'Se connecter'}</button>
    </form>}
    {notice&&<p className="notice">{notice}</p>}
  </section></main>;

  const tabs:{id:Tab;label:string;icon:string}[] = [
    {id:'overview',label:'Vue générale',icon:'⌂'}, {id:'integrations',label:'Intégrations',icon:'◎'},
    {id:'subscriptions',label:'Abonnements',icon:'◷'}, {id:'plans',label:'Formules',icon:'◇'},
    {id:'users',label:'Utilisateurs',icon:'♙'}, {id:'payments',label:'Paiements',icon:'↔'},
    {id:'audit',label:'Journal admin',icon:'≡'},
  ];
  const titles:Record<Tab,string> = {overview:'Vue générale',integrations:'Intégrations et services',subscriptions:'Abonnements',plans:'Formules et tarifs',users:'Comptes utilisateurs',payments:'Historique des paiements',audit:'Journal des actions'};
  return <div className="layout">
    <aside><div className="brand"><img className="brand-mark" src="/brand_symbol.png" alt=""/><strong>GLUCK ONE<br/><small>CENTRE DE PILOTAGE</small></strong></div>
      <nav>{tabs.map(item=><button className={tab===item.id?'selected':''} onClick={()=>setTab(item.id)} key={item.id}><span className="nav-icon">{item.icon}</span>{item.label}</button>)}</nav>
      <div className="session-card"><span className="eyebrow">SESSION ADMIN</span><strong>{session.user.email||'Compte authentifié'}</strong><small>Expiration du jeton<br/>{sessionExpiry}</small></div>
      <button className="signout" onClick={()=>void supabase!.auth.signOut()}>Déconnexion</button>
    </aside>
    <main className="content">
      <header><div><span className="eyebrow">ESPACE SÉCURISÉ · {health?.status==='healthy'?'API DISPONIBLE':'ÉTAT API À VÉRIFIER'}</span><h1>{titles[tab]}</h1><p className="subheading">Administration des services GLUCK ONE</p></div><button className="quiet" disabled={busy} onClick={()=>void refresh()}>{busy?'Actualisation…':'Actualiser les données'}</button></header>
      {notice&&<div className="notice" role="status"><span>{notice}</span><button onClick={()=>setNotice('')}>×</button></div>}
      {tab==='overview'&&<>
        <div className="cards">
          <Metric label="Comptes inscrits" value={overview?.users_total??'—'} hint="Données backend"/>
          <Metric label="Abonnements actifs" value={overview?.subscriptions_active??'—'} hint="Statut enregistré"/>
          <Metric label="Paiements au statut validé" value={`${(overview?.verified_payments_fcfa||0).toLocaleString('fr-FR')} FCFA`} hint="Inclut les validations manuelles consignées"/>
        </div>
        <section className="panel"><div className="section-heading"><div><span className="eyebrow">SANTÉ DES SERVICES</span><h2>État technique</h2></div><span className={`status ${health?.status==='healthy'?'good':'warn'}`}>{health?.status||'non vérifié'}</span></div>
          <div className="health-grid"><HealthItem name="API backend" status={health?.services.backend.status} detail={`Version ${health?.version||'—'} · ${formatDate(health?.checked_at)}`}/><HealthItem name="Base de données" status={health?.services.database.status} detail={`Dernière vérification ${formatDate(health?.services.database.checked_at)}`}/></div>
          <p className="muted">État contrôlé à la demande. La disponibilité d’une URL API ne prouve pas la santé de tous les parcours métier.</p>
        </section>
        <section className="panel"><div className="section-heading"><div><span className="eyebrow">SUIVI</span><h2>Intégrations</h2></div><button className="quiet" onClick={()=>setTab('integrations')}>Gérer les intégrations</button></div>
          <div className="compact-services">{integrations.map(item=><div className="compact-service" key={item.id}><span className="service-dot" data-status={item.status}/><strong>{item.name}</strong><span>{statusLabel(item.status,item.configured)}</span></div>)}</div>
        </section>
      </>}
      {tab==='integrations'&&<>
        <section className="panel info-panel"><h2>Secrets et configuration</h2><p>Les clés API et secrets ne sont ni envoyés à cette page ni stockés dans ses données. Le backend les lit depuis ses variables d’environnement. Aucun gestionnaire de secrets n’est relié à cette console; les modifier exige l’accès sécurisé à l’hébergement.</p></section>
        <div className="integration-grid">{integrations.map(item=><IntegrationCard key={item.id} item={item} result={checks[item.id]} checking={checking===item.id} onCheck={()=>void checkService(item.id)}/>)}</div>
        <section className="panel"><h2>Authentification et rôles</h2><p>La connexion utilise Supabase Auth; chaque appel d’administration est autorisé à nouveau par le backend selon le rôle du profil en base. Le jeton est renouvelé par le client Supabase et expire à l’heure affichée dans la barre latérale.</p><p className="muted">Le code actuel ne définit pas de rôle propriétaire distinct : `admin` et `super_admin` ont les mêmes droits. La révocation globale des sessions et la politique MFA restent à gérer et vérifier dans le projet Supabase.</p></section>
        <section className="panel"><h2>Services non intégrés</h2><p>Notifications, demandes d’assistance, annonces et sauvegarde/restauration ne sont pas connectées à un fournisseur ou à un service backend. Aucun bouton de test ou d’action n’est proposé pour ces fonctions.</p></section>
      </>}
      {tab==='subscriptions'&&<section className="panel table-wrap"><table><thead><tr><th>Compte</th><th>Formule</th><th>Statut</th><th>Début</th><th>Expiration</th><th>Grâce</th><th>Action</th></tr></thead><tbody>{subscriptions.map(item=><tr key={item.id}><td>{item.full_name||item.phone_number||item.user_id}</td><td>{item.plan_code}</td><td><StatusBadge value={item.status}/></td><td>{formatDate(item.started_at)}</td><td>{formatDate(item.expires_at)}</td><td>{item.grace_days} j</td><td><button className="small" onClick={()=>{const user=users.find(row=>row.id===item.user_id);if(user){setActivationUser(user);setPlanCode(item.plan_code);setMonths(1);setAmount(plans.find(plan=>plan.code===item.plan_code)?.monthly_price||0);}}}>Renouveler</button></td></tr>)}</tbody></table>{subscriptions.length===0&&<Empty>Pas d’abonnement enregistré.</Empty>}</section>}
      {tab==='plans'&&<><div className="info-banner">Les tarifs de référence sont Découverte 0, Basique 3 000, Standard 7 500 et Complet 15 000 FCFA/mois. Vérifiez toute modification commerciale avant sauvegarde. Délai de grâce configuré côté serveur : <strong>{graceDays??'—'} jours</strong> (défaut 7).</div><section className="plan-grid">{plans.map(plan=><PlanEditor key={plan.code} plan={plan} features={features} onSave={savePlan}/>)}</section></>}
      {tab==='users'&&<section className="panel table-wrap"><table><thead><tr><th>Nom</th><th>Téléphone</th><th>Rôle backend</th><th>Inscription</th><th>Action</th></tr></thead><tbody>{users.map(user=><tr key={user.id}><td>{user.full_name||'—'}</td><td>{user.phone_number||'—'}</td><td><StatusBadge value={user.role}/></td><td>{formatDate(user.created_at)}</td><td className="actions"><button className="small" onClick={()=>{setActivationUser(user);setPlanCode('basic');setMonths(1);setAmount(plans.find(plan=>plan.code==='basic')?.monthly_price||3000);}}>Abonner</button><button className="small secondary" onClick={()=>void resetPin(user)}>Réinitialiser PIN</button></td></tr>)}</tbody></table>{users.length===0&&<Empty>Aucun compte disponible.</Empty>}<p className="muted">Les rôles sont lus depuis les profils backend. Cette interface ne permet pas de s’attribuer ni d’attribuer un rôle.</p></section>}
      {tab==='payments'&&<section className="panel table-wrap"><p className="muted">N’approuvez une demande manuelle qu’après rapprochement externe de la référence et du montant. Les paiements YengaPay suivent leur webhook.</p><table><thead><tr><th>Date</th><th>Client</th><th>Référence</th><th>Formule</th><th>Moyen</th><th>Montant</th><th>État</th><th>Action</th></tr></thead><tbody>{payments.map(payment=><tr key={payment.id}><td>{formatDate(payment.created_at)}</td><td>{payment.full_name||payment.phone_number||payment.user_id}</td><td>{payment.reference}</td><td>{payment.plan_code||'—'} · {payment.months} mois</td><td>{payment.payment_method}</td><td>{payment.amount.toLocaleString('fr-FR')} FCFA</td><td><StatusBadge value={payment.status}/></td><td>{payment.status==='pending'&&['orange_money','moov_money','telecel_money','wave'].includes(payment.payment_method)?<div className="actions"><button className="small" onClick={()=>{setReviewPayment(payment);setReviewDecision('approve');}}>Approuver</button><button className="small secondary" onClick={()=>{setReviewPayment(payment);setReviewDecision('reject');}}>Refuser</button></div>:'—'}</td></tr>)}</tbody></table>{payments.length===0&&<Empty>Aucun paiement enregistré.</Empty>}</section>}
      {tab==='audit'&&<section className="panel table-wrap"><p className="muted">Journal backend des actions enregistrées. Affichage des 100 entrées les plus récentes.</p><table><thead><tr><th>Date</th><th>Administrateur</th><th>Action</th><th>Cible</th><th>Justification</th></tr></thead><tbody>{audit.map(entry=><tr key={entry.id}><td>{formatDate(entry.created_at)}</td><td>{entry.actor_name||entry.actor_id||'système'}</td><td><code>{entry.action}</code></td><td>{entry.target_id}</td><td className="justification">{entry.justification}</td></tr>)}</tbody></table>{audit.length===0&&<Empty>Aucune entrée de journal.</Empty>}</section>}
    </main>
    {reviewPayment&&reviewDecision&&<div className="modal-backdrop" role="presentation" onClick={event=>{if(event.target===event.currentTarget){setReviewPayment(null);setReviewDecision(null);}}}><section className="modal" role="dialog" aria-modal="true" aria-labelledby="review-title"><button className="modal-close" aria-label="Fermer" onClick={()=>{setReviewPayment(null);setReviewDecision(null);}}>×</button><span className="eyebrow">REVUE DE PAIEMENT</span><h2 id="review-title">{reviewDecision==='approve'?'Approuver la demande':'Refuser la demande'}</h2><p>{reviewPayment.reference} · {reviewPayment.amount.toLocaleString('fr-FR')} FCFA · {reviewPayment.payment_method}</p><form onSubmit={decidePayment}><label>Justification à journaliser<textarea value={reviewJustification} onChange={event=>setReviewJustification(event.target.value)} maxLength={500} rows={3} required/></label><div className="modal-actions"><button type="button" className="quiet" onClick={()=>{setReviewPayment(null);setReviewDecision(null);}}>Annuler</button><button type="submit">{reviewDecision==='approve'?'Confirmer l’approbation':'Confirmer le refus'}</button></div></form></section></div>}
    {activationUser&&<div className="modal-backdrop" role="presentation" onClick={event=>{if(event.target===event.currentTarget)setActivationUser(null);}}><section className="modal" role="dialog" aria-modal="true" aria-labelledby="activation-title"><button className="modal-close" aria-label="Fermer" onClick={()=>setActivationUser(null)}>×</button><span className="eyebrow">OPÉRATION SENSIBLE</span><h2 id="activation-title">Activer ou renouveler</h2><p>{activationUser.full_name||activationUser.phone_number}</p><form onSubmit={activateSubscription}>
      <label>Formule<select value={planCode} onChange={event=>{setPlanCode(event.target.value);const price=plans.find(plan=>plan.code===event.target.value)?.monthly_price||0;setAmount(price*months);}}>{plans.filter(plan=>plan.active).map(plan=><option value={plan.code} key={plan.code}>{plan.label} — {plan.monthly_price.toLocaleString('fr-FR')} FCFA/mois</option>)}</select></label>
      <label>Durée (mois)<input type="number" min="1" max="24" value={months} onChange={event=>{const count=Number(event.target.value);setMonths(count);setAmount((plans.find(plan=>plan.code===planCode)?.monthly_price||0)*count);}} required/></label>
      <label>Montant reçu (FCFA)<input type="number" min="0" step="1" value={amount} onChange={event=>setAmount(Number(event.target.value))} required/></label>
      <label>Référence vérifiée<input value={reference} onChange={event=>setReference(event.target.value)} maxLength={120} required/></label>
      <label>Justification<input value={justification} onChange={event=>setJustification(event.target.value)} maxLength={500} required/></label>
      <p className="muted">Minimum attendu : {((plans.find(plan=>plan.code===planCode)?.monthly_price||0)*months).toLocaleString('fr-FR')} FCFA. Confirmez seulement après vérification du paiement.</p>
      <div className="modal-actions"><button type="button" className="quiet" onClick={()=>setActivationUser(null)}>Annuler</button><button type="submit">Confirmer l’opération</button></div>
    </form></section></div>}
  </div>;
}

function formatDate(value?:string) { return value ? new Date(value).toLocaleString('fr-FR') : '—'; }
function statusLabel(status:string,configured:boolean) { if(status==='reachable')return 'Connexion vérifiée';if(status==='configured_not_checked')return 'Configuré · à tester';if(status==='missing_configuration')return 'Configuration absente';if(status==='not_implemented')return 'Non intégré';if(status==='not_configured')return 'Non configuré';return configured?'Configuré':'Indisponible'; }
function Metric({label,value,hint}:{label:string;value:string|number;hint:string}) { return <article className="metric"><span>{label}</span><strong>{value}</strong><small>{hint}</small></article>; }
function HealthItem({name,status,detail}:{name:string;status?:string;detail:string}) { return <div className="health-item"><span className="service-dot" data-status={status==='healthy'?'healthy':'unavailable'}/><div><strong>{name}</strong><small>{detail}</small></div><StatusBadge value={status||'inconnu'}/></div>; }
function IntegrationCard({item,result,checking,onCheck}:{item:Integration;result?:CheckResult;checking:boolean;onCheck:()=>void}) { return <article className="panel integration-card"><div className="section-heading"><div><span className="eyebrow">{item.id.toUpperCase()}</span><h2>{item.name}</h2></div><span className={`status ${result?.status==='reachable'?'good':item.configured?'warn':'bad'}`}>{statusLabel(result?.status||item.status,item.configured)}</span></div><p>{item.details}</p><dl><div><dt>Configuration</dt><dd>{item.configuration_source||'Aucun fournisseur configuré'}</dd></div>{item.environment&&<div><dt>Environnement</dt><dd>{item.environment}</dd></div>}<div><dt>Dernier test dans cette session</dt><dd>{result?formatDate(result.checked_at):'Aucun'}</dd></div></dl>{result&&<p className="check-message">{result.message}</p>}{item.test_available&&<button disabled={checking} onClick={onCheck}>{checking?'Vérification…':'Tester la connexion'}</button>}</article>; }
function StatusBadge({value}:{value:string}) { const kind=['healthy','reachable','active','verified','super_admin','admin'].includes(value)?'good':['pending','configured_not_checked','expired','suspended'].includes(value)?'warn':'neutral';return <span className={`status ${kind}`}>{value}</span>; }
function Empty({children}:{children:React.ReactNode}) { return <div className="empty">{children}</div>; }
function PlanEditor({plan,features,onSave}:{plan:Plan;features:Feature[];onSave:(plan:Plan)=>void}) {
  const [value,setValue]=useState(plan); useEffect(()=>setValue(plan),[plan]);
  const number=(key:keyof Plan,label:string)=><label>{label}<input type="number" min="0" value={value[key] as number} onChange={event=>setValue({...value,[key]:Number(event.target.value)})}/></label>;
  return <article className="panel plan"><div><span className="eyebrow">{value.code.toUpperCase()}</span><h2>{value.label}</h2></div>{number('monthly_price','Prix mensuel (FCFA)')}{number('max_products','Produits maximum')}{number('max_operations_month','Opérations par mois')}{number('max_open_credits','Crédits ouverts')}{number('history_days','Historique (jours)')}{number('voice_minutes','Minutes vocales')}<label className="check"><input type="checkbox" checked={value.active} onChange={event=>setValue({...value,active:event.target.checked})}/>Formule active</label><details className="feature-editor"><summary>Droits et état technique ({features.length})</summary>{features.map(feature=><label className="feature-row" key={feature.id}><input type="checkbox" checked={Boolean(value.features[feature.id])} onChange={event=>setValue({...value,features:{...value.features,[feature.id]:event.target.checked}})}/><span><strong>{feature.description}</strong><small>{feature.id} · {feature.technical_status} · {feature.status_message}</small></span></label>)}</details><button onClick={()=>{if(window.confirm(`Enregistrer la formule ${value.label} ?`))onSave(value);}}>Enregistrer les changements</button></article>;
}

createRoot(document.getElementById('root')!).render(<React.StrictMode><App/></React.StrictMode>);
