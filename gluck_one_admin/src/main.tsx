import React, { useEffect, useMemo, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { createClient, type Session } from '@supabase/supabase-js';
import './style.css';
import { ProspectingManager } from './ProspectingManager';
import { ProspectingWorkspace } from './ProspectingWorkspace';

const env = import.meta.env;
const apiBase = (env.VITE_API_BASE_URL || '').replace(/\/$/, '');
const configured = Boolean(env.VITE_SUPABASE_URL && env.VITE_SUPABASE_ANON_KEY && apiBase);
const supabase = configured ? createClient(env.VITE_SUPABASE_URL, env.VITE_SUPABASE_ANON_KEY, {
  auth: { persistSession: false, autoRefreshToken: true, detectSessionInUrl: true },
}) : null;

type Plan = {code:string;label:string;description:string;monthly_price:number;billing_period:'monthly'|'annual';period_months:number;sort_order:number;promo_price:number|null;promo_starts_at:string|null;promo_ends_at:string|null;archived:boolean;max_products:number;max_operations_month:number;max_open_credits:number;history_days:number;voice_minutes:number;max_members:number|null;owner_counts_toward_member_limit:boolean|null;features:Record<string,boolean>;active:boolean};
type Overview = {users_total:number;subscriptions_active:number;verified_payments_fcfa:number};
type User = {id:string;phone_number:string;full_name:string|null;role:string;created_at:string};
type AdminProfile = {id:string;full_name:string|null;role:string;must_change_pin:boolean;permissions:string[]};
type AdminPermission = {key:string;label:string;description:string};
type AdminEntry = {id:string;full_name:string|null;phone_number:string|null;created_at:string;permissions:string[]};
type Workspace = {id:string;name:string;type:string;owner_user_id:string;owner_name:string|null;owner_phone:string|null;active_members:number;pending_invitations:number;plan_code:string;subscription_status:string;max_members:number|null;owner_counts_toward_member_limit:boolean|null};
type ManualPaymentMethod = {code:string;name:string;enabled:boolean;number:string;holder_name:string;instructions:string;account_reference:string|null};
type ManualPaymentMethods = {methods:ManualPaymentMethod[];checkout_enabled:boolean;updated_at:string|null;updated_by:string|null};
type Payment = {id:string;user_id:string;full_name:string|null;phone_number:string|null;workspace_id:string|null;workspace_name:string|null;amount:number;payment_method:string;reference:string;plan_code:string|null;months:number;status:string;created_at:string};
type PaymentDetail = {id:string;reference:string;provider_transaction_id:string|null;payment_method:string;status:string;amount:number;currency:string;months:number;plan_code:string|null;plan_snapshot:Record<string,unknown>|null;created_at:string;subscription_id:string|null;verified_by:string|null;customer:{id:string;name:string|null;phone_number:string|null};workspace:{id:string;name:string}|null;audit_events:{action:string;actor_id:string|null;justification:string;created_at:string}[];ipn_event_history_complete:boolean};
type Feature = {id:string;description:string;technical_status:string;status_message:string;plan_access:Record<string,boolean>};
type Subscription = {id:string;user_id:string;workspace_id:string|null;full_name:string|null;phone_number:string|null;plan_code:string;status:string;started_at:string;expires_at:string;grace_days:number;created_at:string};
type AuditEntry = {id:string;actor_id:string|null;actor_name:string|null;action:string;target_id:string;justification:string;old_value:Record<string,unknown>|null;new_value:Record<string,unknown>|null;created_at:string};
type IntegrationCheck = {status:string;checked_at:string|null;message:string};
type Integration = {id:string;name:string;configured:boolean;status:string;configuration_source:string|null;test_available:boolean;details:string;environment?:string;last_check:IntegrationCheck|null;history:IntegrationCheck[]};
type Health = {status:string;version:string;checked_at:string;services:{backend:{status:string;checked_at:string};database:{status:string;checked_at:string}}};
type CheckResult = {service:string;status:string;checked_at:string;message:string};
type PaymentProvider = {provider:string;active_provider:string|null;enabled_for_new_payments:boolean;environment:string;currency:string;credentials_configured:boolean;live_mode_supported:boolean;live_mode_enabled:boolean;live_credentials_configured:boolean;live_mode_block_reason:string|null;callback_configuration:{ipn_https_configured:boolean;return_https_configured:boolean;cancel_https_configured:boolean;public_reachability_verified:boolean};payment_counts:{total:number;pending:number;verified:number;rejected:number};last_verified_payment_at:string|null;last_authenticated_ipn_at:string|null;connection_status:string;last_checked_at:string|null;configuration_source:string;payment_methods_status:string;payment_methods_message:string;legacy_providers:{provider:string;new_payments_enabled:boolean;purpose:string}[];updated_at:string|null;updated_by:string|null};
type LegalDocument = {kind:'terms'|'privacy';title:string;content:string|null;updated_at:string|null};
type ActivitySettings = {cancellation_window_hours:number;default_cancellation_window_hours:number;maximum_hours:number};
type ReadinessStatus = 'VALIDÉ'|'AVERTISSEMENT'|'BLOQUÉ'|'NON VÉRIFIÉ';
type Tab = 'overview'|'launch'|'integrations'|'payment_configuration'|'subscriptions'|'plans'|'users'|'workspaces'|'prospecting'|'payments'|'audit'|'platform'|'admin_access';
const PAYMENT_PAGE_SIZE = 50;
const TAB_PERMISSION:Record<Tab,string|null> = {
  overview:'dashboard.read',launch:null,integrations:'integrations.read',
  payment_configuration:'payment_provider.read',subscriptions:'subscriptions.read',
  plans:'plans.read',users:'users.read',workspaces:'workspaces.read',prospecting:null,
  payments:'payments.read',audit:'audit.read',platform:'platform.read',admin_access:null,
};
function profileHasPermission(profile:AdminProfile|null,permission:string|null) {
  return Boolean(profile&&(profile.role==='super_admin'||(permission!==null&&profile.permissions.includes(permission))));
}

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
  const [draftPlan, setDraftPlan] = useState<Plan>(emptyPlan());
  const [features, setFeatures] = useState<Feature[]>([]);
  const [graceDays, setGraceDays] = useState<number|null>(null);
  const [users, setUsers] = useState<User[]>([]);
  const [adminProfile, setAdminProfile] = useState<AdminProfile|null>(null);
  const [administrators, setAdministrators] = useState<AdminEntry[]>([]);
  const [adminPermissions, setAdminPermissions] = useState<AdminPermission[]>([]);
  const [supportNumber, setSupportNumber] = useState('');
  const [supportEmail, setSupportEmail] = useState('');
  const [legalDocuments, setLegalDocuments] = useState<LegalDocument[]>([]);
  const [cancellationHours, setCancellationHours] = useState(10);
  const [cancellationJustification, setCancellationJustification] = useState('');
  const [workspaces, setWorkspaces] = useState<Workspace[]>([]);
  const [payments, setPayments] = useState<Payment[]>([]);
  const [paymentOffset, setPaymentOffset] = useState(0);
  const [paymentHasMore, setPaymentHasMore] = useState(false);
  const [paymentFilters, setPaymentFilters] = useState({reference:'',status:'',payment_method:'',created_from:'',created_to:''});
  const [paymentDetail, setPaymentDetail] = useState<PaymentDetail|null>(null);
  const [paymentDetailBusy, setPaymentDetailBusy] = useState(false);
  const [subscriptions, setSubscriptions] = useState<Subscription[]>([]);
  const [audit, setAudit] = useState<AuditEntry[]>([]);
  const [integrations, setIntegrations] = useState<Integration[]>([]);
  const [paymentProvider, setPaymentProvider] = useState<PaymentProvider|null>(null);
  const [manualPaymentMethods, setManualPaymentMethods] = useState<ManualPaymentMethods|null>(null);
  const [manualPaymentJustification, setManualPaymentJustification] = useState('');
  const [checks, setChecks] = useState<Record<string,CheckResult>>({});
  const [tab, setTab] = useState<Tab>('overview');
  const [notice, setNotice] = useState('');
  const [busy, setBusy] = useState(false);
  const [checking, setChecking] = useState('');
  const [twilioRecipient, setTwilioRecipient] = useState('');
  const [twilioSending, setTwilioSending] = useState(false);
  const [accessDenied, setAccessDenied] = useState(false);
  const [prospectingUser, setProspectingUser] = useState(false);
  const [activationUser, setActivationUser] = useState<User|null>(null);
  const [activationWorkspaceId, setActivationWorkspaceId] = useState('');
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

  function paymentQuery(filters:typeof paymentFilters, offset:number) {
    const params = new URLSearchParams({limit:String(PAYMENT_PAGE_SIZE+1),offset:String(offset)});
    if(filters.reference.trim()) params.set('reference',filters.reference.trim());
    if(filters.status) params.set('status',filters.status);
    if(filters.payment_method) params.set('payment_method',filters.payment_method);
    if(filters.created_from) params.set('created_from',new Date(`${filters.created_from}T00:00:00`).toISOString());
    if(filters.created_to) params.set('created_to',new Date(`${filters.created_to}T23:59:59.999`).toISOString());
    return `/admin/payments?${params.toString()}`;
  }

  async function refresh(target:Tab=tab) {
    if (!token) return;
    setBusy(true);
    setNotice('');
    let access:AdminProfile;
    try {
      access=await request<AdminProfile>('/admin/access/me');
      setAdminProfile(access);
      setAccessDenied(false);
      setProspectingUser(false);
    } catch(error) {
      if(error instanceof ApiError&&error.status===401) {
        setNotice('La session a expiré ou a été révoquée. Reconnectez-vous.');
        setBusy(false);
        await supabase?.auth.signOut({scope:'local'});
        return;
      }
      if(error instanceof ApiError&&error.status===403) {
        try {
          const activities=await request<unknown[]>('/prospecting/activities');
          if(activities.length) {
            setAdminProfile(null);
            setProspectingUser(true);
            setAccessDenied(false);
            setBusy(false);
            return;
          }
        } catch { /* Keep the normal access-denied response when no activity is available. */ }
        setAccessDenied(true);
        setNotice('Ce compte authentifié ne possède pas un rôle administrateur.');
        setBusy(false);
        return;
      }
      setNotice(`Impossible de vérifier le rôle administrateur : ${String(error)}`);
      setBusy(false);
      return;
    }
    const jobs:Array<{label:string;promise:Promise<unknown>;apply:(value:unknown)=>void}> = [];
    const add = <T,>(label:string,path:string,apply:(value:T)=>void) => {
      jobs.push({label,promise:request<T>(path),apply:value=>apply(value as T)});
    };
    switch(target) {
      case 'overview':
        add('Vue générale','/admin/overview',setOverview);
        add('Santé','/admin/health',setHealth);
        add<{services:Integration[]}>('Intégrations','/admin/integrations',value=>setIntegrations(value.services));
        break;
      case 'launch':
        add('Santé','/admin/health',setHealth);
        add<{services:Integration[]}>('Intégrations','/admin/integrations',value=>setIntegrations(value.services));
        add('Formules','/admin/plans',setPlans);
        add<{configured:boolean;whatsapp_number:string|null;email:string|null}>('Contact assistance','/admin/support/contact',value=>{setSupportNumber(value.whatsapp_number||'');setSupportEmail(value.email||'');});
        add<{documents:LegalDocument[]}>('Documents juridiques','/admin/legal-documents',value=>setLegalDocuments(value.documents));
        add('Configuration des paiements','/admin/payment-provider',setPaymentProvider);
        break;
      case 'integrations':
        add<{services:Integration[]}>('Intégrations','/admin/integrations',value=>setIntegrations(value.services));
        break;
      case 'payment_configuration':
        add('Configuration des paiements','/admin/payment-provider',setPaymentProvider);
        if(access.role==='super_admin') add('Coordonnées Mobile Money','/admin/manual-payment-methods',setManualPaymentMethods);
        break;
      case 'subscriptions':
        add('Abonnements','/admin/subscriptions',setSubscriptions);
        if(access.role==='super_admin'||access.permissions.includes('users.read')) add('Utilisateurs','/admin/users',setUsers);
        if(access.role==='super_admin'||access.permissions.includes('workspaces.read')) add('Espaces de travail','/admin/workspaces',setWorkspaces);
        if(access.role==='super_admin'||access.permissions.includes('plans.read')) add('Formules','/admin/plans',setPlans);
        break;
      case 'plans':
        add('Formules','/admin/plans',setPlans);
        add('Registre des fonctionnalités','/admin/feature-registry',setFeatures);
        add<{grace_days:number}>('Période de grâce','/admin/subscription-settings',value=>setGraceDays(value.grace_days));
        break;
      case 'users':
        add('Utilisateurs','/admin/users',setUsers);
        if(access.role==='super_admin'||access.permissions.includes('workspaces.read')) add('Espaces de travail','/admin/workspaces',setWorkspaces);
        if(access.role==='super_admin'||access.permissions.includes('plans.read')) add('Formules','/admin/plans',setPlans);
        break;
      case 'workspaces':
        add('Espaces de travail','/admin/workspaces',setWorkspaces);
        break;
      case 'prospecting':
        break;
      case 'payments':
        jobs.push({label:'Paiements',promise:request<Payment[]>(paymentQuery(paymentFilters,0)),apply:value=>{
          const page=value as Payment[];
          setPayments(page.slice(0,PAYMENT_PAGE_SIZE));
          setPaymentOffset(Math.min(page.length,PAYMENT_PAGE_SIZE));
          setPaymentHasMore(page.length>PAYMENT_PAGE_SIZE);
        }});
        break;
      case 'audit':
        add('Journal','/admin/audit-log',setAudit);
        break;
      case 'platform':
        add<{configured:boolean;whatsapp_number:string|null;email:string|null}>('Contact assistance','/admin/support/contact',value=>{setSupportNumber(value.whatsapp_number||'');setSupportEmail(value.email||'');});
        add<{documents:LegalDocument[]}>('Documents juridiques','/admin/legal-documents',value=>setLegalDocuments(value.documents));
        add<ActivitySettings>('Règle d’annulation','/admin/activity-settings',value=>setCancellationHours(value.cancellation_window_hours));
        break;
      case 'admin_access':
        add<AdminEntry[]>('Administrateurs','/admin/administrators',setAdministrators);
        add<AdminPermission[]>('Droits disponibles','/admin/permissions',setAdminPermissions);
        add('Utilisateurs','/admin/users?limit=500',setUsers);
        break;
    }
    const results = await Promise.allSettled(jobs.map(job=>job.promise));
    const expired = results.some(result => result.status === 'rejected' && result.reason instanceof ApiError && result.reason.status === 401);
    if (expired) {
      setNotice('La session a expiré ou a été révoquée. Reconnectez-vous.');
      setBusy(false);
      await supabase?.auth.signOut({scope:'local'});
      return;
    }
    const errors: string[] = [];
    results.forEach((result,index) => {
      const job=jobs[index];
      if (result.status === 'fulfilled') job.apply(result.value);
      else errors.push(`${job.label}: ${String(result.reason)}`);
    });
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
  useEffect(() => { if (token) void refresh(tab); },[token,tab]);
  useEffect(() => {
    if(!adminProfile) return;
    const allowed = (Object.keys(TAB_PERMISSION) as Tab[]).filter(id =>
      id==='admin_access' ? adminProfile.role==='super_admin' :
      id==='launch'||id==='prospecting' ? adminProfile.role==='super_admin' : profileHasPermission(adminProfile,TAB_PERMISSION[id]));
    if(!allowed.includes(tab)&&allowed.length) setTab(allowed[0]);
  },[adminProfile,tab]);

  async function login(event:React.FormEvent) {
    event.preventDefault();
    if (!supabase) return;
    setAccessDenied(false);setProspectingUser(false);
    setBusy(true); setNotice('');
    const {error} = await supabase.auth.signInWithPassword({email,password});
    if (error) setNotice(error.message);
    setPassword(''); setBusy(false);
  }
  async function savePlan(plan:Plan) {
    if (!can('plans.manage')) {
      setNotice('La gestion des formules n’est pas accordée à votre compte.'); return;
    }
    try {
      const commercialPlan={...plan,features:{...plan.features}};
      for(const feature of features) if(feature.technical_status!=='available') commercialPlan.features[feature.id]=false;
      await request(`/admin/plans/${plan.code}`,{method:'PUT',body:JSON.stringify(commercialPlan)});
      setNotice(`Formule ${plan.label} enregistrée.`); await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  async function createPlan(plan:Plan) {
    if (!can('plans.manage')) {
      setNotice('La gestion des formules n’est pas accordée à votre compte.'); return;
    }
    try {
      const commercialPlan={...plan,features:{...plan.features}};
      for(const feature of features) if(feature.technical_status!=='available') commercialPlan.features[feature.id]=false;
      await request('/admin/plans',{method:'POST',body:JSON.stringify(commercialPlan)});
      setNotice(`Formule ${plan.label} créée.`); setDraftPlan(emptyPlan()); await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  async function saveSupportContact(event:React.FormEvent) {
    event.preventDefault();
    if (!can('support_contact.manage')) { setNotice('Ce droit n’est pas accordé à votre compte.'); return; }
    try {
      const result=await request<{configured:boolean;whatsapp_number:string|null;email:string|null}>('/admin/support/contact',{
        method:'PUT',body:JSON.stringify({whatsapp_number:supportNumber.trim()||null,email:supportEmail.trim()||null}),
      });
      setSupportNumber(result.whatsapp_number||'');
      setSupportEmail(result.email||'');
      setNotice(result.configured?'Coordonnées d’assistance enregistrées et journalisées.':'Coordonnées d’assistance supprimées.');
      await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  async function saveCancellationWindow(event:React.FormEvent) {
    event.preventDefault();
    if (!can('activity_settings.manage')) { setNotice('La modification du délai d’annulation n’est pas accordée à votre compte.'); return; }
    try {
      const saved=await request<ActivitySettings>('/admin/activity-settings',{
        method:'PUT',body:JSON.stringify({hours:cancellationHours,justification:cancellationJustification.trim()}),
      });
      setCancellationHours(saved.cancellation_window_hours);
      setCancellationJustification('');
      setNotice(`Délai d’annulation réglé à ${saved.cancellation_window_hours} h. Changement journalisé.`);
    } catch(error) { setNotice(String(error)); }
  }
  async function saveLegalDocument(document:LegalDocument) {
    if (!can('legal_documents.manage')) {
      setNotice('La modification des documents juridiques n’est pas accordée à votre compte.'); return;
    }
    if (!document.content?.trim()) {
      setNotice('Ajoutez le texte complet du document avant de le publier.'); return;
    }
    if (!window.confirm(`Publier immédiatement « ${document.title} » pour tous les utilisateurs ? Vérifiez les coordonnées et les champs à compléter avant publication. La version précédente restera dans le journal administrateur.`)) return;
    try {
      const saved = await request<LegalDocument>(`/admin/legal-documents/${document.kind}`,{
        method:'PUT',body:JSON.stringify({title:document.title,content:document.content}),
      });
      setLegalDocuments(previous=>previous.map(item=>item.kind===saved.kind?saved:item));
      setNotice(`${saved.title} enregistré et journalisé.`);
    } catch(error) { setNotice(String(error)); }
  }
  async function checkService(service:string) {
    setChecking(service); setNotice('');
    setChecks(previous=>{const next={...previous};delete next[service];return next;});
    try {
      const result = await request<CheckResult>(`/admin/integrations/${service}/check`,{method:'POST'});
      setChecks(previous=>({...previous,[service]:result}));
      setIntegrations(previous=>previous.map(item=>item.id===service?{...item,status:result.status,
        last_check:{status:result.status,checked_at:result.checked_at,message:result.message},
        history:[{status:result.status,checked_at:result.checked_at,message:result.message},...item.history].slice(0,5)}:item));
      setNotice(result.message);
    } catch(error) { setNotice(String(error)); }
    finally { setChecking(''); }
  }
  async function sendTwilioSandboxTest() {
    if (!/^\+[1-9][0-9]{7,14}$/.test(twilioRecipient)) {
      setNotice('Saisissez un numéro autorisé au format international, par exemple +226…'); return;
    }
    setTwilioSending(true); setNotice('');
    try {
      const result = await request<{status:string;message_sid:string;message:string}>(
        '/admin/integrations/twilio-whatsapp/test-message',
        {method:'POST',body:JSON.stringify({recipient:twilioRecipient})});
      setChecks(previous=>({...previous,twilio_whatsapp:{service:'twilio_whatsapp',status:result.status,
        checked_at:new Date().toISOString(),message:`Message Sandbox soumis (${result.status}). Confirmez la réception sur le téléphone; le rappel de livraison est une vérification distincte.`}}));
      setNotice('Demande envoyée au Sandbox Twilio. Le statut « queued » ou « sent » ne prouve pas la réception sur le téléphone.');
    } catch(error) { setNotice(String(error)); }
    finally { setTwilioSending(false); }
  }
  async function savePaydunyaStatus(enabled:boolean) {
    const isLive=paymentProvider?.environment==='live';
    const environment=isLive?'Live':'Sandbox';
    const impact=isLive?' Cette action autorise de nouveaux paiements réels.':' Les transactions existantes ne seront pas modifiées.';
    if (!window.confirm(`${enabled?'Activer':'Désactiver'} PayDunya ${environment} pour les nouvelles demandes de paiement ?${impact}`)) return;
    try {
      const result = await request<PaymentProvider>('/admin/payment-provider',{
        method:'PUT',body:JSON.stringify({enabled}),
      });
      setPaymentProvider(result);
      setNotice(`PayDunya ${environment} ${enabled?'activé':'désactivé'} pour les nouvelles demandes. Changement journalisé.`);
      await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  function updateManualPaymentMethod(code:string, patch:Partial<ManualPaymentMethod>) {
    setManualPaymentMethods(previous=>previous?({...previous,methods:previous.methods.map(method=>method.code===code?({...method,...patch}):method)}):previous);
  }
  async function saveManualPaymentMethods() {
    if(!manualPaymentMethods || manualPaymentJustification.trim().length<5) {
      setNotice('Ajoutez une justification d’au moins 5 caractères.'); return;
    }
    try {
      const methods=Object.fromEntries(manualPaymentMethods.methods.map(({code,name,...config})=>[code,config]));
      const result=await request<ManualPaymentMethods>('/admin/manual-payment-methods',{
        method:'PUT',body:JSON.stringify({methods,checkout_enabled:manualPaymentMethods.checkout_enabled,justification:manualPaymentJustification.trim()}),
      });
      setManualPaymentMethods(result);
      setManualPaymentJustification('');
      setNotice('Coordonnées Mobile Money enregistrées et action journalisée.');
    } catch(error) { setNotice(String(error)); }
  }
  async function searchPayments(event?:React.FormEvent) {
    event?.preventDefault();
    await fetchPaymentPage(paymentFilters);
  }
  async function fetchPaymentPage(filters:typeof paymentFilters) {
    setBusy(true); setNotice('');
    try {
      const page=await request<Payment[]>(paymentQuery(filters,0));
      setPayments(page.slice(0,PAYMENT_PAGE_SIZE));
      setPaymentOffset(Math.min(page.length,PAYMENT_PAGE_SIZE));
      setPaymentHasMore(page.length>PAYMENT_PAGE_SIZE);
    }
    catch(error) { setNotice(String(error)); }
    finally { setBusy(false); }
  }
  async function loadMorePayments() {
    if (!paymentHasMore||busy) return;
    setBusy(true); setNotice('');
    try {
      const page=await request<Payment[]>(paymentQuery(paymentFilters,paymentOffset));
      setPayments(previous=>[...previous,...page.slice(0,PAYMENT_PAGE_SIZE)]);
      setPaymentOffset(previous=>previous+Math.min(page.length,PAYMENT_PAGE_SIZE));
      setPaymentHasMore(page.length>PAYMENT_PAGE_SIZE);
    }
    catch(error) { setNotice(String(error)); }
    finally { setBusy(false); }
  }
  async function showPaymentDetail(payment:Payment) {
    setPaymentDetail(null); setPaymentDetailBusy(true); setNotice('');
    try { setPaymentDetail(await request<PaymentDetail>(`/admin/payments/${payment.id}`)); }
    catch(error) { setNotice(String(error)); }
    finally { setPaymentDetailBusy(false); }
  }
  async function activateSubscription(event:React.FormEvent) {
    event.preventDefault();
    if (!activationUser) return;
    const selectedPlan = plans.find(plan=>plan.code===planCode);
    const minimum = selectedPlan ? planAmount(selectedPlan,months) : 0;
    if (!Number.isFinite(minimum) || amount < minimum) {
      setNotice(`Le montant doit être au moins ${minimum.toLocaleString('fr-FR')} FCFA pour cette formule et cette durée.`);
      return;
    }
    if (!window.confirm(`Confirmer l’activation de ${selectedPlan?.label || planCode} pour ${months} mois au compte ${activationUser.full_name || activationUser.phone_number} ?`)) return;
    try {
      await request('/admin/subscriptions/activate',{method:'POST',body:JSON.stringify({
        user_id:activationUser.id,workspace_id:activationWorkspaceId||null,plan_code:planCode,payment_amount:amount,months,
        payment_method:'manual',reference,justification,
      })});
      setNotice(`Abonnement enregistré. Vérifiez la référence de paiement ${reference}.`);
      setActivationUser(null); setReference(''); setJustification(''); await refresh();
    } catch(error) { setNotice(String(error)); }
  }
  async function resetPin(user:User) {
    const justification=window.prompt(`Motif à inscrire au journal pour l’assistance au compte de ${user.full_name||user.phone_number} :`);
    if(!justification||justification.trim().length<5) { setNotice('Indiquez un motif d’au moins 5 caractères.'); return; }
    if (!window.confirm(`Réinitialiser l’accès de ${user.full_name||user.phone_number} ? Un mot de passe provisoire sera affiché une seule fois et devra être changé à la prochaine connexion.`)) return;
    try {
      const result=await request<{temporary_password:string}>('/admin/users/'+user.id+'/reset-pin',{method:'POST',body:JSON.stringify({justification:justification.trim()})});
      setNotice(`Mot de passe provisoire (à transmettre par un canal privé, changement exigé à la connexion) : ${result.temporary_password}`);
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
  const can=(permission:string)=>profileHasPermission(adminProfile,permission);

  async function saveAdminAccess(userId:string, role:'merchant'|'admin', permissions:string[], reason:string) {
    try {
      await request(`/admin/users/${userId}/admin-access`,{method:'PUT',body:JSON.stringify({role,permissions,justification:reason})});
      setNotice('Accès administrateur enregistré et inscrit au journal.');
      await refresh('admin_access');
    } catch(error) { setNotice(String(error)); }
  }

  if (!configured) return <main className="setup"><img className="brand-mark" src="/brand_symbol.png" alt="Logo CIME"/><h1>CIME <b>ADMIN</b></h1><p>Configurez les accès de l’environnement autorisé pour ouvrir la vraie console.</p><p>Aucune clé secrète ne doit être placée dans le frontend.</p></main>;
  if (!session || (accessDenied&&!prospectingUser)) return <main className="login"><section className="login-card">
    <img className="brand-mark" src="/brand_symbol.png" alt="Logo CIME"/><h1>CIME <b>ADMIN</b></h1>
    <p>{accessDenied?'Accès refusé : rôle administrateur requis.':'Console d’administration sécurisée'}</p>
    {accessDenied ? <button onClick={()=>{void supabase!.auth.signOut();setAccessDenied(false);}}>Changer de compte</button> : <form onSubmit={login}>
      <label>Adresse e-mail<input type="email" autoComplete="username" value={email} onChange={e=>setEmail(e.target.value)} required/></label>
      <label>Mot de passe<input type="password" autoComplete="current-password" value={password} onChange={e=>setPassword(e.target.value)} required/></label>
      <button disabled={busy}>{busy?'Connexion…':'Se connecter'}</button>
    </form>}
    {notice&&<p className="notice">{notice}</p>}
  </section></main>;
  if(prospectingUser)return <ProspectingWorkspace request={request} signOut={()=>void supabase!.auth.signOut()}/>;

  const tabs:{id:Tab;label:string;icon:string}[] = [
    {id:'overview',label:'Vue générale',icon:'⌂'}, {id:'launch',label:'Préparation lancement',icon:'✓'}, {id:'integrations',label:'Intégrations',icon:'◎'},
    {id:'payment_configuration',label:'Prestataire de paiement',icon:'¤'},
    {id:'subscriptions',label:'Abonnements',icon:'◷'}, {id:'plans',label:'Formules',icon:'◇'},
    {id:'users',label:'Utilisateurs',icon:'♙'}, {id:'workspaces',label:'Entreprises',icon:'▦'}, {id:'prospecting',label:'Prospection',icon:'⌕'}, {id:'payments',label:'Paiements',icon:'↔'},
    {id:'audit',label:'Journal admin',icon:'≡'}, {id:'platform',label:'Paramètres plateforme',icon:'⚙'},
    {id:'admin_access',label:'Accès administrateurs',icon:'♧'},
  ];
  const visibleTabs=tabs.filter(item=>item.id==='admin_access'||item.id==='launch'||item.id==='prospecting'?adminProfile?.role==='super_admin':profileHasPermission(adminProfile,TAB_PERMISSION[item.id]));
  const titles:Record<Tab,string> = {overview:'Vue générale',launch:'Préparation au lancement',integrations:'Intégrations et services',payment_configuration:'Configuration des paiements',subscriptions:'Abonnements',plans:'Formules et quotas',users:'Comptes utilisateurs',workspaces:'Entreprises et équipes',prospecting:'Activités de prospection',payments:'Historique des paiements',audit:'Journal des actions',platform:'Paramètres plateforme',admin_access:'Accès administrateurs'};
  return <div className="layout">
    <aside><div className="brand"><img className="brand-mark" src="/brand_symbol.png" alt=""/><strong>CIME<br/><small>CENTRE DE PILOTAGE</small></strong></div>
      <nav>{visibleTabs.map(item=><button className={tab===item.id?'selected':''} onClick={()=>setTab(item.id)} key={item.id}><span className="nav-icon">{item.icon}</span>{item.label}</button>)}</nav>
      <div className="session-card"><span className="eyebrow">SESSION ADMIN</span><strong>{session.user.email||'Compte authentifié'}</strong><small>Expiration du jeton<br/>{sessionExpiry}</small></div>
      <button className="signout" onClick={()=>void supabase!.auth.signOut()}>Déconnexion</button>
    </aside>
    <main className="content">
      <header><div><span className="eyebrow">ESPACE SÉCURISÉ · {health?.status==='healthy'?'API DISPONIBLE':'ÉTAT API À VÉRIFIER'}</span><h1>{titles[tab]}</h1><p className="subheading">Administration des services CIME</p></div><button className="quiet" disabled={busy} onClick={()=>void refresh()}>{busy?'Actualisation…':'Actualiser les données'}</button></header>
      {notice&&<div className="notice" role="status"><span>{notice}</span><button onClick={()=>setNotice('')}>×</button></div>}
      {busy&&<section className="panel" role="status" aria-live="polite">Chargement des données de {titles[tab]}…</section>}
      <div hidden={busy}>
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
        <section className="panel"><div className="section-heading"><div><span className="eyebrow">GO / NO-GO</span><h2>Préparation au lancement</h2></div><button className="quiet" onClick={()=>setTab('launch')}>Consulter les contrôles</button></div>
          <p className="muted">La santé API et les paramètres ne suffisent pas à prouver les migrations, l’isolation, les paiements, les sauvegardes ou les builds. Consultez les preuves disponibles et les blocages.</p>
        </section>
      </>}
      {tab==='launch'&&<LaunchReadiness health={health} integrations={integrations} paymentProvider={paymentProvider} plans={plans} adminProfile={adminProfile} supportNumber={supportNumber} legalDocuments={legalDocuments} checks={checks}/>}
      {tab==='integrations'&&<>
        <section className="panel info-panel"><h2>Secrets et configuration</h2><p>Les clés API et secrets ne sont ni envoyés à cette page ni stockés dans ses données. Le backend les lit depuis ses variables d’environnement. Aucun gestionnaire de secrets n’est relié à cette console; les modifier exige l’accès sécurisé à l’hébergement.</p><p className="muted">Les vérifications réseau sont enregistrées dans le journal d’administration sans contenu de secret. Un statut « connexion vérifiée » prouve seulement le contrôle décrit sur la carte, jamais le fonctionnement complet d’un parcours métier.</p></section>
        <div className="integration-grid">{integrations.map(item=><IntegrationCard key={item.id} item={item} result={checks[item.id]} checking={checking===item.id} onCheck={()=>void checkService(item.id)} twilioRecipient={twilioRecipient} onTwilioRecipientChange={setTwilioRecipient} twilioSending={twilioSending} onTwilioSend={()=>void sendTwilioSandboxTest()}/>)}</div>
        <section className="panel"><h2>Authentification et rôles</h2><p>La connexion utilise Supabase Auth; chaque appel d’administration est autorisé à nouveau par le backend selon le rôle du profil en base. Le jeton est renouvelé par le client Supabase et expire à l’heure affichée dans la barre latérale.</p><p className="muted">Le Super Administrateur attribue des droits distincts à chaque administrateur. Le serveur vérifie chaque action et inscrit les changements sensibles au journal. La console est séparée de l’application CIME, mais son hébergement public doit être protégé par l’autorisation du backend. Le test JWKS ne valide ni MFA, ni révocation des sessions, ni récupération de compte; ces paramètres restent à vérifier dans Supabase Auth. Le tableau de bord STAGING signale actuellement la protection contre les mots de passe compromis comme désactivée.</p></section>
        <section className="panel"><h2>Portée des services</h2><p>Les cartes indiquent ce qui est configuré, ce qui a répondu à un contrôle et ce qui reste absent. Le contact d’assistance est enregistré comme réglage de plateforme, mais il n’existe pas encore de gestion des tickets. Notifications, annonces et sauvegarde/restauration ne sont pas intégrées. Les preuves de sauvegarde et de restauration doivent être produites hors de cette console avant le pilote.</p></section>
      </>}
      {tab==='payment_configuration'&&<>
        <section className="panel info-panel"><span className="eyebrow">PRESTATAIRE ACTUEL</span><h2>PayDunya · {paymentProvider?.environment?.toUpperCase()||'INCONNU'}</h2>
          <p>Cette console peut activer ou suspendre les nouvelles demandes. Le mode Live exige les variables PayDunya Live dans l’environnement serveur de production et le garde-fou PAYDUNYA_LIVE_ENABLED=true. Les clés restent côté backend; aucune transaction réelle n’est créée par cette page.</p>
          {paymentProvider&&<div className="provider-status-grid">
            <div><span>Prestataire actif</span><strong>{paymentProvider.active_provider||'Aucun'}</strong></div>
            <div><span>Nouvelles demandes</span><strong>{paymentProvider.enabled_for_new_payments?'Activées':'Désactivées'}</strong></div>
            <div><span>Environnement</span><strong>{paymentProvider.environment.toUpperCase()}</strong></div>
            <div><span>Devise</span><strong>{paymentProvider.currency}</strong></div>
            <div><span>Identifiants côté serveur</span><strong>{paymentProvider.credentials_configured?'Présents':'Absents ou invalides'}</strong></div>
            <div><span>Connexion fournisseur</span><strong>{paymentProvider.connection_status==='not_checked'?'Non testée':paymentProvider.connection_status}</strong></div>
            <div><span>Dernière vérification réseau</span><strong>{paymentProvider.last_checked_at?formatDate(paymentProvider.last_checked_at):'Aucune'}</strong></div>
          </div>}
          {paymentProvider&&<div className="payment-provider-metrics" aria-label="Résumé des paiements PayDunya"><div><span>Demandes enregistrées</span><strong>{paymentProvider.payment_counts.total}</strong></div><div><span>En attente</span><strong>{paymentProvider.payment_counts.pending}</strong></div><div><span>Confirmées côté serveur</span><strong>{paymentProvider.payment_counts.verified}</strong></div><div><span>Refusées</span><strong>{paymentProvider.payment_counts.rejected}</strong></div><div><span>Dernier IPN authentifié</span><strong>{paymentProvider.last_authenticated_ipn_at?formatDate(paymentProvider.last_authenticated_ipn_at):'Aucun journal disponible'}</strong></div><div><span>Dernier paiement confirmé</span><strong>{paymentProvider.last_verified_payment_at?formatDate(paymentProvider.last_verified_payment_at):'Aucun journal disponible'}</strong></div></div>}
          {paymentProvider&&<p className="muted">URLs HTTPS configurées (format uniquement) : IPN {paymentProvider.callback_configuration.ipn_https_configured?'oui':'non'} · retour {paymentProvider.callback_configuration.return_https_configured?'oui':'non'} · annulation {paymentProvider.callback_configuration.cancel_https_configured?'oui':'non'}. La disponibilité publique n’est pas testée depuis la console.</p>}
          {paymentProvider&&<><p>{paymentProvider.payment_methods_message}</p><p className="muted">Méthodes de paiement : disponibilité non vérifiée. {paymentProvider.configuration_source}.</p>
            {paymentProvider.updated_at&&<p className="muted">Dernière modification du réglage : {formatDate(paymentProvider.updated_at)} · {paymentProvider.updated_by||'administrateur'}</p>}
            {adminProfile?.role==='super_admin'?<button disabled={!paymentProvider.enabled_for_new_payments&&!paymentProvider.credentials_configured} title={!paymentProvider.enabled_for_new_payments&&!paymentProvider.credentials_configured?'Configurez les identifiants PayDunya côté serveur avant activation.':''} onClick={()=>void savePaydunyaStatus(!paymentProvider.enabled_for_new_payments)}>{paymentProvider.enabled_for_new_payments?'Désactiver PayDunya pour les nouveaux paiements':'Activer PayDunya pour les nouveaux paiements'}</button>:<p className="muted">La modification est réservée au Super Administrateur.</p>}
          </>}
        </section>
        <section className="panel">
          <div className="section-heading"><div><span className="eyebrow">DÉPÔT DIRECT</span><h2>Coordonnées Mobile Money</h2></div></div>
          <p className="muted">Ces coordonnées sont conservées côté backend. Chaque déclaration reste en attente jusqu’à vérification de la réception réelle du dépôt.</p>
          {manualPaymentMethods&&<label className="checkbox-label"><input type="checkbox" checked={manualPaymentMethods.checkout_enabled} onChange={event=>setManualPaymentMethods(previous=>previous?({...previous,checkout_enabled:event.target.checked}):previous)}/><strong>Ouvrir cette page depuis « Payer maintenant »</strong></label>}
          {manualPaymentMethods?.methods.map(method=><div className="integration-card" key={method.code}>
            <label className="checkbox-label"><input type="checkbox" checked={method.enabled} onChange={event=>updateManualPaymentMethod(method.code,{enabled:event.target.checked})}/><strong>{method.name}</strong></label>
            <div className="form-grid">
              <label>Numéro de réception<input value={method.number} onChange={event=>updateManualPaymentMethod(method.code,{number:event.target.value})} placeholder="+226…"/></label>
              <label>Nom du titulaire<input value={method.holder_name} onChange={event=>updateManualPaymentMethod(method.code,{holder_name:event.target.value})}/></label>
              <label>Référence ou identifiant du compte<input value={method.account_reference||''} onChange={event=>updateManualPaymentMethod(method.code,{account_reference:event.target.value||null})}/></label>
              <label>Instructions<textarea value={method.instructions} onChange={event=>updateManualPaymentMethod(method.code,{instructions:event.target.value})} rows={3}/></label>
            </div>
          </div>)}
          {manualPaymentMethods?.updated_at&&<p className="muted">Dernière modification : {formatDate(manualPaymentMethods.updated_at)}</p>}
          {adminProfile?.role==='super_admin'?<><label>Justification du changement<input value={manualPaymentJustification} onChange={event=>setManualPaymentJustification(event.target.value)} minLength={5} maxLength={500}/></label><button disabled={!manualPaymentMethods} onClick={()=>void saveManualPaymentMethods()}>Enregistrer les coordonnées</button></>:<p className="muted">La configuration des numéros est réservée au Super Administrateur.</p>}
        </section>
        <section className="panel"><h2>Clés et état du compte marchand</h2><p>Les clés ne sont ni reçues ni affichées dans le navigateur. Leur configuration ou rotation nécessite l’accès sécurisé à l’hébergement du backend. Aucun contrôle de connexion PayDunya ne crée automatiquement de facture.</p><p>Les moyens de paiement proposés par PayDunya dépendent du compte marchand et doivent être confirmés dans le tableau de bord fournisseur. YengaPay est conservé pour l’historique et reste désactivé pour les nouveaux paiements.</p></section>
      </>}
      {tab==='subscriptions'&&<section className="panel table-wrap"><table><thead><tr><th>Compte / entreprise</th><th>Formule</th><th>Statut</th><th>Début</th><th>Expiration</th><th>Grâce</th><th>Action</th></tr></thead><tbody>{subscriptions.map(item=><tr key={item.id}><td>{item.full_name||item.phone_number||item.user_id}<small>{workspaces.find(space=>space.id===item.workspace_id)?.name||item.workspace_id||'Espace personnel historique'}</small></td><td>{item.plan_code}</td><td><StatusBadge value={item.status}/></td><td>{formatDate(item.started_at)}</td><td>{formatDate(item.expires_at)}</td><td>{item.grace_days} j</td><td>{can('subscriptions.manage')&&can('users.read')&&can('plans.read')&&can('workspaces.read')&&<button className="small" onClick={()=>{const user=users.find(row=>row.id===item.user_id);if(user){const selected=plans.find(plan=>plan.code===item.plan_code);const months=selected?.period_months===12?12:1;setActivationUser(user);setActivationWorkspaceId(item.workspace_id||'');setPlanCode(item.plan_code);setMonths(months);setAmount(selected?planAmount(selected,months):0);}}}>Renouveler</button>}</td></tr>)}</tbody></table>{subscriptions.length===0&&<Empty>Pas d’abonnement enregistré.</Empty>}</section>}
      {tab==='plans'&&<><div className="info-banner">Prix, promotions, plafonds et droits sont modifiables par le Super Administrateur ou par les administrateurs auxquels le droit « Gestion des formules » a été accordé. Une nouvelle souscription reçoit la nouvelle configuration; les abonnements déjà vendus conservent leurs conditions enregistrées. Délai de grâce : <strong>{graceDays??'—'} jours</strong>.</div><section className="plan-grid">{can('plans.manage')?<><PlanEditor key="new-plan" plan={draftPlan} features={features} onSave={createPlan} canManageSeats create/>{plans.map(plan=><PlanEditor key={plan.code} plan={plan} features={features} onSave={savePlan} canManageSeats/>)}</>:plans.map(plan=><PlanSummary key={plan.code} plan={plan} features={features}/>)}</section>{!can('plans.manage')&&<p className="muted">Consultation seule : le droit de modification n’est pas accordé à ce compte.</p>}</>}
      {tab==='users'&&<section className="panel table-wrap"><table><thead><tr><th>Nom</th><th>Téléphone</th><th>Rôle backend</th><th>Inscription</th><th>Action</th></tr></thead><tbody>{users.map(user=><tr key={user.id}><td>{user.full_name||'—'}</td><td>{user.phone_number||'—'}</td><td><StatusBadge value={user.role}/></td><td>{formatDate(user.created_at)}</td><td className="actions">{can('subscriptions.manage')&&can('plans.read')&&can('workspaces.read')&&user.role==='merchant'&&<button className="small" onClick={()=>{setActivationUser(user);setActivationWorkspaceId(workspaces.find(space=>space.owner_user_id===user.id&&space.type==='personal')?.id||'');setPlanCode('basic');setMonths(1);setAmount(plans.find(plan=>plan.code==='basic')?.monthly_price||3000);}}>Abonner</button>}{can('users.auth_support')&&user.id!==adminProfile?.id&&(user.role!=='super_admin'&&(adminProfile?.role==='super_admin'||user.role!=='admin'))&&<button className="small secondary" onClick={()=>void resetPin(user)}>Réinitialiser accès</button>}</td></tr>)}</tbody></table>{users.length===0&&<Empty>Aucun compte disponible.</Empty>}<p className="muted">Les actions sensibles exigent un droit dédié, une justification et un contrôle côté serveur. Les comptes propriétaire et administrateurs ne peuvent être réinitialisés que par le Super Administrateur.</p></section>}
      {tab==='workspaces'&&<section className="panel table-wrap"><p className="muted">Vue de supervision. Les changements de membres restent sous le contrôle du propriétaire de chaque espace; les quotas non définis restent bloqués.</p><table><thead><tr><th>Entreprise</th><th>Propriétaire</th><th>Abonnement</th><th>Membres actifs</th><th>Invitations en attente</th><th>Limite configurée</th></tr></thead><tbody>{workspaces.map(item=><tr key={item.id}><td><strong>{item.name}</strong><small>{item.type} · {item.id}</small></td><td>{item.owner_name||'—'}<small>{item.owner_phone||item.owner_user_id}</small></td><td>{item.plan_code} · {item.subscription_status}</td><td>{item.active_members}</td><td>{item.pending_invitations}</td><td>{item.max_members===null?'Non configurée':`${item.max_members} · propriétaire ${item.owner_counts_toward_member_limit===true?'inclus':item.owner_counts_toward_member_limit===false?'exclu':'à définir'}`}</td></tr>)}</tbody></table>{workspaces.length===0&&<Empty>Aucun espace enregistré.</Empty>}</section>}
      {tab==='prospecting'&&adminProfile?.role==='super_admin'&&<ProspectingManager request={request}/>}
      {tab==='payments'&&<section className="panel table-wrap"><p className="muted">Les résultats proviennent de l’API admin. PayDunya confirme le statut côté backend avant activation. Le journal d’audit disponible n’est pas un flux exhaustif des notifications du fournisseur. Les demandes manuelles doivent être rapprochées extérieurement avant approbation.</p>
        <form className="payment-filters" onSubmit={event=>void searchPayments(event)}>
          <label>Référence<input value={paymentFilters.reference} maxLength={120} onChange={event=>setPaymentFilters({...paymentFilters,reference:event.target.value})} placeholder="Rechercher une référence"/></label>
          <label>Prestataire<select value={paymentFilters.payment_method} onChange={event=>setPaymentFilters({...paymentFilters,payment_method:event.target.value})}><option value="">Tous</option><option value="paydunya">PayDunya</option><option value="yengapay">YengaPay historique</option><option value="manual">Manuel</option></select></label>
          <label>Statut<select value={paymentFilters.status} onChange={event=>setPaymentFilters({...paymentFilters,status:event.target.value})}><option value="">Tous</option><option value="pending">En attente</option><option value="verified">Vérifié</option><option value="rejected">Refusé</option></select></label>
          <label>Du<input type="date" value={paymentFilters.created_from} onChange={event=>setPaymentFilters({...paymentFilters,created_from:event.target.value})}/></label>
          <label>Au<input type="date" value={paymentFilters.created_to} onChange={event=>setPaymentFilters({...paymentFilters,created_to:event.target.value})}/></label>
          <div className="payment-filter-actions"><button type="submit" disabled={busy}>Filtrer</button><button type="button" className="quiet" disabled={busy} onClick={()=>{const cleared={reference:'',status:'',payment_method:'',created_from:'',created_to:''};setPaymentFilters(cleared);void fetchPaymentPage(cleared);}}>Effacer</button></div>
        </form>
        <p className="muted">{payments.length} transaction(s) affichée(s) · pages de {PAYMENT_PAGE_SIZE} maximum.</p>
         <table><thead><tr><th>Date</th><th>Client / espace</th><th>Référence</th><th>Formule</th><th>Moyen</th><th>Montant</th><th>État</th><th>Actions</th></tr></thead><tbody>{payments.map(payment=><tr key={payment.id}><td>{formatDate(payment.created_at)}</td><td>{payment.full_name||payment.phone_number||payment.user_id}<small>{payment.workspace_name||payment.workspace_id||'Aucun espace rattaché'}</small></td><td>{payment.reference}</td><td>{payment.plan_code||'—'} · {payment.months} mois</td><td>{payment.payment_method}</td><td>{payment.amount.toLocaleString('fr-FR')} FCFA</td><td><StatusBadge value={payment.status}/></td><td className="actions"><button className="small quiet" onClick={()=>void showPaymentDetail(payment)}>Détail</button>{can('payments.review')&&payment.status==='pending'&&['orange_money','moov_money','telecel_money','wave'].includes(payment.payment_method)&&<><button className="small" onClick={()=>{setReviewPayment(payment);setReviewDecision('approve');}}>Approuver</button><button className="small secondary" onClick={()=>{setReviewPayment(payment);setReviewDecision('reject');}}>Refuser</button></>}</td></tr>)}</tbody></table>{payments.length===0&&<Empty>Aucun paiement ne correspond aux filtres.</Empty>}
        {paymentHasMore&&<button className="quiet" disabled={busy} onClick={()=>void loadMorePayments()}>{busy?'Chargement…':'Charger les paiements suivants'}</button>}
      </section>}
      {tab==='audit'&&<section className="panel table-wrap"><p className="muted">Journal backend des actions enregistrées. Les changements de quotas montrent les valeurs avant/après, l’auteur, la date et la formule.</p><table><thead><tr><th>Date</th><th>Administrateur</th><th>Action</th><th>Cible / formule</th><th>Justification</th><th>Valeurs</th></tr></thead><tbody>{audit.map(entry=><tr key={entry.id}><td>{formatDate(entry.created_at)}</td><td>{entry.actor_name||entry.actor_id||'système'}</td><td><code>{entry.action}</code></td><td>{entry.target_id}</td><td className="justification">{entry.justification}</td><td><code>{JSON.stringify({avant:entry.old_value,apres:entry.new_value})}</code></td></tr>)}</tbody></table>{audit.length===0&&<Empty>Aucune entrée de journal.</Empty>}</section>}
      {tab==='admin_access'&&adminProfile?.role==='super_admin'&&<AdminAccessManager users={users} administrators={administrators} permissions={adminPermissions} onSave={saveAdminAccess}/>}
      {tab==='platform'&&<><section className="panel"><span className="eyebrow">VENTES ET ACHATS</span><h2>Délai de retour et d’annulation</h2><p>La durée s’applique à partir de l’enregistrement de la vente ou de l’achat. Les retours restent inscrits dans l’historique; les remboursements indiqués sont ceux que l’utilisateur confirme avoir réellement effectués ou reçus.</p>{can('activity_settings.manage')?<form onSubmit={saveCancellationWindow}><label>Délai autorisé (heures)<input type="number" min={1} max={72} value={cancellationHours} onChange={event=>setCancellationHours(Number(event.target.value))} required/></label><small>Valeur initiale : 10 heures. Maximum autorisé : 72 heures.</small><label>Justification<textarea value={cancellationJustification} onChange={event=>setCancellationJustification(event.target.value)} minLength={8} maxLength={500} rows={2} required/></label><button type="submit">Enregistrer le délai</button></form>:<p><strong>{cancellationHours} h</strong><br/>Consultation seule : le droit de modification n’est pas accordé.</p>}</section><section className="panel"><span className="eyebrow">ASSISTANCE</span><h2>Coordonnées publiques de CIME</h2><p>Ces coordonnées seront visibles par les utilisateurs. Elles ne modifient pas l’adresse utilisée pour se connecter à cette console.</p>{can('support_contact.manage')?<form onSubmit={saveSupportContact}><label>Numéro WhatsApp<input type="tel" inputMode="tel" placeholder="+226XXXXXXXX" pattern="[+][1-9][0-9]{7,14}" value={supportNumber} onChange={event=>setSupportNumber(event.target.value)} aria-describedby="support-number-help"/></label><small id="support-number-help">+ puis le code pays et le numéro, sans espaces ni tirets.</small><label>E-mail de contact<input type="email" autoComplete="email" maxLength={320} placeholder="assistance@exemple.com" value={supportEmail} onChange={event=>setSupportEmail(event.target.value)}/></label><small>Ces coordonnées sont publiques; ne saisissez pas un e-mail ou numéro privé sans vouloir le publier.</small><button type="submit">Enregistrer les coordonnées</button></form>:<p><strong>WhatsApp :</strong> {supportNumber||'Non configuré'}<br/><strong>E-mail :</strong> {supportEmail||'Non configuré'}<br/><span className="muted">Consultation seule : le droit de modification n’est pas accordé.</span></p>}</section><section className="panel"><span className="eyebrow">DOCUMENTS PUBLICS</span><h2>Conditions d’utilisation et confidentialité</h2><p>Le texte publié est affiché dans l’application. Chaque modification est conservée dans le journal administrateur. Remplacez le texte complet et faites valider les mentions juridiques avant le pilote payant.</p>{legalDocuments.map(document=><form className="legal-editor" key={document.kind} onSubmit={event=>{event.preventDefault();void saveLegalDocument(document);}}><label>{document.title}<textarea value={document.content||''} maxLength={30000} minLength={100} rows={14} placeholder="Collez ou rédigez ici le texte complet destiné aux utilisateurs." onChange={event=>setLegalDocuments(previous=>previous.map(item=>item.kind===document.kind?{...item,content:event.target.value}:item))} required/></label><small>{document.content?.length||0}/30 000 caractères{document.updated_at?` · Dernière mise à jour ${formatDate(document.updated_at)}`:' · Aucune version serveur enregistrée'}</small>{can('legal_documents.manage')?<button type="submit">Publier « {document.title} »</button>:<p className="muted">Consultation seule : le droit de modification n’est pas accordé.</p>}</form>)}</section><section className="panel"><h2>Historique de configuration</h2><p>Les changements de documents et de paramètres sont journalisés avec leurs valeurs avant/après, l’administrateur et la date.</p><button className="quiet" onClick={()=>setTab('audit')}>Consulter le journal</button></section></>}
      </div>
    </main>
    {(paymentDetailBusy||paymentDetail)&&<div className="modal-backdrop" role="presentation" onClick={event=>{if(event.target===event.currentTarget){setPaymentDetail(null);setPaymentDetailBusy(false);}}}><section className="modal payment-detail-modal" role="dialog" aria-modal="true" aria-labelledby="payment-detail-title"><button className="modal-close" aria-label="Fermer" onClick={()=>{setPaymentDetail(null);setPaymentDetailBusy(false);}}>×</button><span className="eyebrow">TRANSACTION · DONNÉES BACKEND</span><h2 id="payment-detail-title">Détail du paiement</h2>{paymentDetailBusy?<p role="status">Chargement du détail…</p>:paymentDetail&&<><div className="payment-detail-grid"><div><small>Référence</small><strong>{paymentDetail.reference}</strong></div><div><small>Prestataire</small><strong>{paymentDetail.payment_method}</strong></div><div><small>Statut enregistré</small><StatusBadge value={paymentDetail.status}/></div><div><small>Montant</small><strong>{paymentDetail.amount.toLocaleString('fr-FR')} {paymentDetail.currency}</strong></div><div><small>Formule</small><strong>{paymentDetail.plan_code||'—'} · {paymentDetail.months} mois</strong></div><div><small>Créé le</small><strong>{formatDate(paymentDetail.created_at)}</strong></div><div><small>Client</small><strong>{paymentDetail.customer.name||paymentDetail.customer.phone_number||paymentDetail.customer.id}</strong></div><div><small>Espace</small><strong>{paymentDetail.workspace?.name||'Aucun espace rattaché'}</strong></div><div><small>Identifiant prestataire</small><strong>{paymentDetail.provider_transaction_id||'Non disponible'}</strong></div><div><small>Abonnement lié</small><strong>{paymentDetail.subscription_id||'Non activé'}</strong></div></div><h3>Événements d’audit enregistrés</h3>{paymentDetail.audit_events.length?<ul className="payment-audit-events">{paymentDetail.audit_events.map((entry,index)=><li key={`${entry.action}-${entry.created_at}-${index}`}><strong>{entry.action}</strong><small>{formatDate(entry.created_at)} · {entry.actor_id||'service webhook'}</small><p>{entry.justification}</p></li>)}</ul>:<p className="muted">Aucun événement d’audit associé à cette transaction.</p>}<p className="muted">Le backend ne conserve pas un historique complet des notifications PayDunya anciennes. Seules les notifications authentifiées reçues après déploiement de la journalisation apparaîtront ici. Aucun lien de paiement ni secret n’est exposé.</p></>}</section></div>}
    {reviewPayment&&reviewDecision&&<div className="modal-backdrop" role="presentation" onClick={event=>{if(event.target===event.currentTarget){setReviewPayment(null);setReviewDecision(null);}}}><section className="modal" role="dialog" aria-modal="true" aria-labelledby="review-title"><button className="modal-close" aria-label="Fermer" onClick={()=>{setReviewPayment(null);setReviewDecision(null);}}>×</button><span className="eyebrow">REVUE DE PAIEMENT</span><h2 id="review-title">{reviewDecision==='approve'?'Approuver la demande':'Refuser la demande'}</h2><p>{reviewPayment.reference} · {reviewPayment.amount.toLocaleString('fr-FR')} FCFA · {reviewPayment.payment_method}</p><form onSubmit={decidePayment}><label>Justification à journaliser<textarea value={reviewJustification} onChange={event=>setReviewJustification(event.target.value)} maxLength={500} rows={3} required/></label><div className="modal-actions"><button type="button" className="quiet" onClick={()=>{setReviewPayment(null);setReviewDecision(null);}}>Annuler</button><button type="submit">{reviewDecision==='approve'?'Confirmer l’approbation':'Confirmer le refus'}</button></div></form></section></div>}
    {activationUser&&<div className="modal-backdrop" role="presentation" onClick={event=>{if(event.target===event.currentTarget)setActivationUser(null);}}><section className="modal" role="dialog" aria-modal="true" aria-labelledby="activation-title"><button className="modal-close" aria-label="Fermer" onClick={()=>setActivationUser(null)}>×</button><span className="eyebrow">OPÉRATION SENSIBLE</span><h2 id="activation-title">Activer ou renouveler</h2><p>{activationUser.full_name||activationUser.phone_number}</p><form onSubmit={activateSubscription}>
      <label>Espace bénéficiaire<select value={activationWorkspaceId} onChange={event=>setActivationWorkspaceId(event.target.value)}><option value="">Espace personnel (créé si absent)</option>{workspaces.filter(space=>space.owner_user_id===activationUser.id).map(space=><option key={space.id} value={space.id}>{space.name} · {space.type}</option>)}</select></label>
      <label>Formule<select value={planCode} onChange={event=>{const chosen=plans.find(plan=>plan.code===event.target.value);setPlanCode(event.target.value);const period=chosen?.period_months||1;const count=months%period===0?months:period;setMonths(count);setAmount(chosen?planAmount(chosen,count):0);}}>{plans.filter(plan=>plan.active&&!plan.archived).map(plan=><option value={plan.code} key={plan.code}>{plan.label} — {plan.monthly_price.toLocaleString('fr-FR')} FCFA/mois de base</option>)}</select></label>
      <label>Durée (mois)<input type="number" min={plans.find(plan=>plan.code===planCode)?.period_months||1} max="24" step={plans.find(plan=>plan.code===planCode)?.period_months||1} value={months} onChange={event=>{const count=Number(event.target.value);setMonths(count);const selected=plans.find(plan=>plan.code===planCode);setAmount(selected?planAmount(selected,count):0);}} required/></label>
      {months>0&&months%12===0&&<p className="muted">Tarif annuel appliqué : 10 mensualités facturées pour 12 mois d’accès.</p>}
      <label>Montant reçu (FCFA)<input type="number" min="0" step="1" value={amount} onChange={event=>setAmount(Number(event.target.value))} required/></label>
      <label>Référence vérifiée<input value={reference} onChange={event=>setReference(event.target.value)} maxLength={120} required/></label>
      <label>Justification<input value={justification} onChange={event=>setJustification(event.target.value)} maxLength={500} required/></label>
      <p className="muted">Minimum attendu pour la période configurée : {(plans.find(plan=>plan.code===planCode)?planAmount(plans.find(plan=>plan.code===planCode)!,months):0).toLocaleString('fr-FR')} FCFA. Confirmez seulement après vérification du paiement.</p>
      <div className="modal-actions"><button type="button" className="quiet" onClick={()=>setActivationUser(null)}>Annuler</button><button type="submit">Confirmer l’opération</button></div>
    </form></section></div>}
  </div>;
}

function AdminAccessManager({users,administrators,permissions,onSave}:{users:User[];administrators:AdminEntry[];permissions:AdminPermission[];onSave:(userId:string,role:'merchant'|'admin',permissions:string[],reason:string)=>Promise<void>}) {
  const [selectedId,setSelectedId]=useState('');
  const [selectedRole,setSelectedRole]=useState<'merchant'|'admin'>('merchant');
  const [selectedPermissions,setSelectedPermissions]=useState<string[]>([]);
  const [reason,setReason]=useState('');
  const target=users.find(user=>user.id===selectedId);
  useEffect(()=>{
    const user=users.find(row=>row.id===selectedId);
    const current=administrators.find(row=>row.id===selectedId);
    setSelectedRole(user?.role==='admin'?'admin':'merchant');
    setSelectedPermissions(current?.permissions||[]);
  },[selectedId,users,administrators]);
  const eligibleUsers=users.filter(user=>user.role==='merchant'||user.role==='admin');
  const togglePermission=(key:string)=>setSelectedPermissions(previous=>previous.includes(key)?previous.filter(item=>item!==key):[...previous,key]);
  const submit=async(event:React.FormEvent)=>{
    event.preventDefault();
    if(!target||reason.trim().length<5)return;
    await onSave(target.id,selectedRole,selectedRole==='admin'?selectedPermissions:[],reason.trim());
    setReason('');
  };
  return <>
    <section className="panel info-panel"><span className="eyebrow">CONSOLE PRIVÉE · SUPER ADMINISTRATEUR</span><h2>Accès des administrateurs</h2><p>Le Super Administrateur choisit les personnes et les droits accordés. Chaque changement est contrôlé par l’API et inscrit au journal avec son motif. Le rôle propriétaire ne peut pas être délégué ni modifié depuis cet écran.</p></section>
    <section className="panel"><span className="eyebrow">PROMOUVOIR, MODIFIER OU RETIRER DES DROITS</span><h2>Compte à gérer</h2>
      <form onSubmit={submit}>
        <label>Utilisateur<select value={selectedId} onChange={event=>setSelectedId(event.target.value)} required><option value="">Choisir un compte utilisateur</option>{eligibleUsers.map(user=><option key={user.id} value={user.id}>{user.full_name||user.phone_number||user.id} · {user.role==='admin'?'Administrateur':'Compte utilisateur'}</option>)}</select></label>
        {eligibleUsers.length===0&&<p className="muted">Aucun compte admissible n’est chargé. Consultez la section Utilisateurs.</p>}
        {selectedId&&<>
          <label>Rôle<select value={selectedRole} onChange={event=>setSelectedRole(event.target.value as 'merchant'|'admin')}><option value="merchant">Compte utilisateur — aucun droit admin</option><option value="admin">Administrateur délégué</option></select></label>
          {selectedRole==='admin'&&<fieldset className="permission-list"><legend>Droits accordés</legend>{permissions.map(permission=><label className="permission-option" key={permission.key}><input type="checkbox" checked={selectedPermissions.includes(permission.key)} onChange={()=>togglePermission(permission.key)}/><span><strong>{permission.label}</strong><small>{permission.description}</small></span></label>)}</fieldset>}
          <label>Motif à conserver dans le journal<textarea value={reason} onChange={event=>setReason(event.target.value)} minLength={5} maxLength={500} rows={3} required placeholder="Ex. prise en charge du support client pendant le pilote"/></label>
          <p className="muted">Un administrateur sans droit attribué ne peut ouvrir aucune section protégée. Les actions sensibles restent toujours vérifiées côté serveur.</p>
          <button type="submit" disabled={reason.trim().length<5}>{selectedRole==='admin'?(target?.role==='admin'?'Enregistrer les droits':'Promouvoir en administrateur'):'Retirer les droits et revenir au compte utilisateur'}</button>
        </>}
      </form>
    </section>
    <section className="panel table-wrap"><h2>Administrateurs délégués</h2><table><thead><tr><th>Nom</th><th>Téléphone</th><th>Droits actifs</th></tr></thead><tbody>{administrators.map(item=><tr key={item.id}><td>{item.full_name||'—'}</td><td>{item.phone_number||'—'}</td><td>{item.permissions.length?item.permissions.map(key=>permissions.find(permission=>permission.key===key)?.label||key).join(' · '):'Aucun droit attribué'}</td></tr>)}</tbody></table>{administrators.length===0&&<Empty>Aucun administrateur délégué.</Empty>}</section>
  </>;
}

function formatDate(value?:string|null) { return value ? new Date(value).toLocaleString('fr-FR') : '—'; }
function planAmount(plan:Plan,months:number) {
  if(plan.period_months<1||months<1||months%plan.period_months!==0)return Number.NaN;
  const now=Date.now(), starts=plan.promo_starts_at?Date.parse(plan.promo_starts_at):Number.NEGATIVE_INFINITY;
  const ends=plan.promo_ends_at?Date.parse(plan.promo_ends_at):Number.POSITIVE_INFINITY;
  const price=plan.promo_price!==null&&now>=starts&&now<ends?plan.promo_price:plan.monthly_price;
  if(plan.period_months===1)return price*(Math.floor(months/12)*10+(months%12));
  return price*10*(months/plan.period_months);
}
function emptyPlan():Plan { return {code:'',label:'',description:'',monthly_price:0,billing_period:'monthly',period_months:1,sort_order:100,promo_price:null,promo_starts_at:null,promo_ends_at:null,archived:false,max_products:0,max_operations_month:0,max_open_credits:0,history_days:0,voice_minutes:0,max_members:null,owner_counts_toward_member_limit:null,features:{},active:true}; }
function statusLabel(status:string,configured:boolean) { if(status==='connection_verified'||status==='reachable')return 'Connexion vérifiée';if(status==='operational')return 'Opérationnel';if(status==='configured'||status==='configured_not_checked')return 'Configuré · à vérifier';if(status==='not_configured'||status==='missing_configuration')return 'Non configuré';if(status==='not_implemented')return 'Non intégré';if(status==='degraded')return 'Dégradé';if(status==='unavailable')return 'Indisponible';if(status==='manual_review_required')return 'Validation externe requise';return configured?'Configuré':'État inconnu'; }
function isPrivateAdminHost(hostname:string) {
  return hostname==='localhost'||hostname==='127.0.0.1'||hostname==='[::1]'||hostname==='::1';
}
function LaunchReadiness({health,integrations,paymentProvider,plans,adminProfile,supportNumber,legalDocuments,checks}:{health:Health|null;integrations:Integration[];paymentProvider:PaymentProvider|null;plans:Plan[];adminProfile:AdminProfile|null;supportNumber:string;legalDocuments:LegalDocument[];checks:Record<string,CheckResult>}) {
  const databaseHealthy=health?.status==='healthy'&&health.services.backend.status==='healthy'&&health.services.database.status==='healthy';
  const legalDocumentsPublished=legalDocuments.length===2&&legalDocuments.every(document=>Boolean(document.updated_at&&document.content&&document.content.trim().length>=100));
  const paymentMode=paymentProvider?.environment?.toLowerCase()||'';
  const sandboxMode=paymentMode.includes('sandbox')||paymentMode.includes('test');
  const rows:{title:string;status:ReadinessStatus;risk:string;detail:string;action:string;checkedAt?:string;source:string}[]=[
    {title:'Backend et base configurée',status:!health?'NON VÉRIFIÉ':databaseHealthy?'VALIDÉ':'BLOQUÉ',risk:'CRITIQUE',detail:health?`Contrôle de disponibilité API et requête DB · ${health.version}`:'Le point de santé n’a pas répondu dans cette session.',action:'Actualiser le point de santé; en cas d’échec, corriger la connexion du backend.',checkedAt:health?.checked_at,source:'Contrôle live /admin/health'},
    {title:'Session et rôle administrateur',status:adminProfile?.role==='super_admin'?'AVERTISSEMENT':'BLOQUÉ',risk:'ÉLEVÉ',detail:adminProfile?`Session autorisée pour le rôle ${adminProfile.role}; le refus d’un compte ordinaire n’est pas exécuté par ce tableau.`:'Profil administrateur non chargé.',action:'Effectuer les tests positifs et négatifs de contrôle des routes sur l’environnement cible.',source:'Session et profil de la console'},
    {title:'Historique des migrations staging',status:'NON VÉRIFIÉ',risk:'CRITIQUE',detail:'Lecture externe du 14 novembre : les 17 migrations présentes localement apparaissent dans le ledger staging. Cette console ne relit pas le ledger en direct et ne confirme ni les politiques RLS effectives ni le schéma complet.',action:'Relire le ledger sur le commit candidat, puis tester Auth, RLS et les parcours sur des comptes de test avant toute qualification.',checkedAt:'2026-11-14',source:'Observation Supabase staging en lecture seule; historique ponctuel, pas un contrôle live'},
    {title:'Conditions d’utilisation et confidentialité',status:legalDocumentsPublished?'AVERTISSEMENT':legalDocuments.length===2?'BLOQUÉ':'NON VÉRIFIÉ',risk:'CRITIQUE',detail:legalDocumentsPublished?'Deux documents sont publiés depuis la console. Leur validation juridique et les coordonnées obligatoires restent à confirmer.':legalDocuments.length===2?'Les brouillons sont préchargés, mais aucune version n’est publiée sur le service.':'Les documents n’ont pas été chargés depuis l’API.',action:'Compléter les informations manquantes, faire relire les textes et publier les deux versions avant le pilote.',source:'API /admin/legal-documents; publication journalisée'},
    {title:'Auth, RLS et isolation multi-espaces',status:'NON VÉRIFIÉ',risk:'CRITIQUE',detail:'Les résultats Auth/RLS ne sont pas exposés à cette console; l’absence de compte Auth de test empêche un parcours réel de bout en bout.',action:'Créer des comptes de test contrôlés sur staging et exécuter les tests d’accès autorisé/refusé.',source:'Contrôle externe requis'},
    {title:'PayDunya Sandbox et IPN',status:'BLOQUÉ',risk:'CRITIQUE',detail:paymentProvider?`${paymentProvider.provider} · ${paymentProvider.environment} · ${paymentProvider.credentials_configured?'identifiants présents côté serveur':'identifiants Sandbox absents'} · ${paymentProvider.connection_status==='not_checked'?'connexion non vérifiée':paymentProvider.connection_status}. Aucun paiement Sandbox de bout en bout n’est prouvé.`:'Configuration de paiement indisponible dans la session.',action:'Configurer les identifiants Sandbox dans l’hébergement et une URL IPN HTTPS, puis effectuer un test Sandbox volontaire.',checkedAt:paymentProvider?.last_checked_at||undefined,source:'Paramètres backend + preuve de paiement Sandbox absente'},
    {title:'Catalogue et quotas',status:plans.length?'AVERTISSEMENT':'BLOQUÉ',risk:'ÉLEVÉ',detail:plans.length?`${plans.length} formules chargées depuis le backend. Cela ne prouve pas les tests de concurrence ni la configuration du quota DISCOVERY.`:'Aucun catalogue de formules n’a été chargé.',action:'Vérifier les tests de changement de formule, de siège concurrent et la règle métier du quota DISCOVERY.',source:'Données API /admin/plans'},
    {title:'Support WhatsApp',status:supportNumber?'AVERTISSEMENT':'BLOQUÉ',risk:'MOYEN',detail:supportNumber?'Un numéro est configuré; l’ouverture et l’envoi volontaire depuis Android, iOS, Windows et Web ne sont pas vérifiés ici.':'Aucun numéro WhatsApp n’est configuré; aucun numéro par défaut n’est inventé.',action:'Configurer le numéro officiel, puis vérifier le lien Click-to-Chat sur les plateformes cibles.',source:'Paramètre plateforme /admin/support/contact'},
    {title:'Sauvegarde et restauration',status:'BLOQUÉ',risk:'CRITIQUE',detail:'Aucun service de sauvegarde/restauration intégré ou test de restauration isolée n’est exposé par le backend.',action:'Configurer la sauvegarde du fournisseur, conserver une procédure de restauration et en faire un exercice sur une copie isolée.',source:'Fonction non intégrée dans le backend'},
    {title:'Notifications, tickets et incidents',status:'BLOQUÉ',risk:'MOYEN',detail:'Ces fonctions ne sont pas reliées à un backend et à un canal de notification opérationnel.',action:'Définir le fournisseur et le périmètre, puis développer les parcours avec journalisation et consentement.',source:'Fonctions non intégrées'},
    {title:'Builds et parcours Flutter/Windows',status:'NON VÉRIFIÉ',risk:'ÉLEVÉ',detail:'Cette console ne peut pas certifier qu’un APK/AAB ou paquet Windows correspond au commit courant ni remplacer les tests sur appareil.',action:'Construire à partir du commit candidat, vérifier les empreintes, puis tester les parcours sur appareils cibles.',source:'Contrôle de livraison externe requis'},
  ];
  const paydunyaChecks:{title:string;status:ReadinessStatus;risk:string;detail:string;action:string;checkedAt?:string;source:string}[]=[
    {title:'Environnement Sandbox verrouillé',status:paymentProvider?.environment?.toLowerCase()==='sandbox'&&!paymentProvider.live_mode_enabled?'VALIDÉ':'BLOQUÉ',risk:'CRITIQUE',detail:`Mode renvoyé par le backend : ${paymentProvider?.environment||'inconnu'} · Live ${paymentProvider?.live_mode_enabled?'actif':'désactivé'}.`,action:'Conserver le verrou Sandbox jusqu’à la validation formelle du compte marchand et une autorisation humaine distincte.',checkedAt:paymentProvider?.last_checked_at||undefined,source:'API réelle /admin/payment-provider'},
    {title:'Configuration des identifiants Sandbox',status:paymentProvider?.credentials_configured?'AVERTISSEMENT':'BLOQUÉ',risk:'ÉLEVÉ',detail:paymentProvider?.credentials_configured?'Les trois valeurs attendues sont présentes; leur présence ne prouve ni leur validité ni une disponibilité réseau.':'Identifiants absents ou configuration invalide.',action:'Confirmer ces identifiants dans l’espace sécurisé de l’hébergement et effectuer un test Sandbox volontaire.',source:'Indicateur backend sans lecture des valeurs secrètes'},
    {title:'Tests de création de paiement',status:'NON VÉRIFIÉ',risk:'ÉLEVÉ',detail:'La console ne lance pas de création de facture; aucun test Sandbox externe n’est attesté ici.',action:'Exécuter le parcours de test contrôlé et conserver la référence de preuve.',source:'Aucune transaction de contrôle lancée par la console'},
    {title:'Authentification IPN et confirmation serveur',status:'NON VÉRIFIÉ',risk:'CRITIQUE',detail:'Aucune nouvelle notification n’est générée par cette page. Le backend doit authentifier l’IPN puis relire le statut auprès de PayDunya.',action:'Valider le flux dans un test Sandbox de bout en bout et consulter l’événement d’audit reçu.',checkedAt:paymentProvider?.last_authenticated_ipn_at||undefined,source:'Statut runtime et événement signé reçu, si disponible'},
    {title:'Notifications répétées et idempotence',status:'NON VÉRIFIÉ',risk:'CRITIQUE',detail:'Les répétitions sont auditées après déploiement; cette console ne rejoue pas de webhook et ne prétend pas avoir éprouvé le cas en production.',action:'Vérifier le test automatisé de callback répété et confirmer qu’un seul abonnement est créé.',checkedAt:paymentProvider?.last_authenticated_ipn_at||undefined,source:'Audit runtime incomplet avant déploiement de cette version'},
    {title:'Montant et devise XOF',status:paymentProvider?.currency==='XOF'?'AVERTISSEMENT':'BLOQUÉ',risk:'CRITIQUE',detail:`Devise backend : ${paymentProvider?.currency||'inconnue'}. L’affichage ne remplace pas la comparaison serveur avec la facture confirmée.`,action:'Conserver le contrôle exact du montant XOF côté serveur et exécuter les tests de mismatch.',source:'API réelle /admin/payment-provider; scénario de mismatch à tester'},
    {title:'Délais, erreurs et rapprochement',status:'AVERTISSEMENT',risk:'ÉLEVÉ',detail:'Le client réseau a un délai borné; aucun rejeu automatique n’est activé. Une issue réseau inconnue exige un rapprochement par référence pour éviter une double facture.',action:'Exercer les erreurs réseau Sandbox et suivre la procédure de rapprochement avant toute nouvelle demande.',source:'Configuration et comportement backend; aucun test réseau externe dans la console'},
    {title:'Configuration Live et clés marchandes',status:paymentProvider?.live_credentials_configured?'NON VÉRIFIÉ':'BLOQUÉ',risk:'CRITIQUE',detail:paymentProvider?.live_mode_block_reason||'Le mode Live exige une configuration séparée côté serveur; aucune clé n’est lue dans cette console.',action:'Après les validations Sandbox et l’accord de lancement, déposer les clés Live uniquement dans l’environnement de production; ne jamais les coller dans cette console.',source:'Garde-fou backend; clés non lues et fournisseur non appelé'},
    {title:'URL IPN de production HTTPS',status:'BLOQUÉ',risk:'CRITIQUE',detail:paymentProvider?.callback_configuration.ipn_https_configured?'Une URL HTTPS est configurée pour le Sandbox; sa disponibilité publique et une URL Live distincte ne sont pas vérifiées.':'Aucune URL IPN HTTPS n’est configurée.',action:'Configurer puis tester l’URL IPN Live sur l’hébergement après obtention du compte marchand.',source:'Configuration backend; reachability indiquée séparément'},
    {title:'URL de retour et d’annulation de production',status:'BLOQUÉ',risk:'ÉLEVÉ',detail:'Les URLs Sandbox ne constituent pas une configuration de retour Live; aucune URL Live distincte n’est activée.',action:'Valider les URLs publiques de production et leur comportement avec l’application avant le basculement.',source:'Pas de configuration Live dans le backend'},
    {title:'Statuts et historique des commandes',status:'AVERTISSEMENT',risk:'ÉLEVÉ',detail:`${paymentProvider?.payment_counts.total??0} paiement(s) PayDunya connus · ${paymentProvider?.payment_counts.pending??0} en attente · ${paymentProvider?.payment_counts.verified??0} vérifié(s) · ${paymentProvider?.payment_counts.rejected??0} refusé(s). Aucun statut remboursement distinct n’est implémenté.`,action:'Valider le rapprochement des statuts et le traitement des remboursements dans le compte marchand avant ouverture commerciale.',checkedAt:paymentProvider?.last_verified_payment_at||undefined,source:'Agrégats réels de subscription_payments; seules les transitions existantes sont affichées'},
    {title:'Permissions Super Administrateur',status:adminProfile?.role==='super_admin'?'AVERTISSEMENT':'BLOQUÉ',risk:'ÉLEVÉ',detail:adminProfile?`Session actuelle : ${adminProfile.role}. La console ne remplace pas le test négatif des routes avec un compte ordinaire.`:'Aucun profil admin chargé.',action:'Exécuter les tests positifs et négatifs des routes sur le commit candidat et vérifier le journal d’audit.',source:'Profil réel de session; refus ordinaire non exécuté par cette vue'},
    {title:'Parcours Sandbox de bout en bout',status:'BLOQUÉ',risk:'CRITIQUE',detail:'Aucune preuve d’un paiement Sandbox réel de bout en bout n’est enregistrée ici; les tests simulés ne sont pas une transaction fournisseur.',action:'Le responsable du compte marchand doit lancer et rapprocher un scénario Sandbox volontaire, sans paiement Live.',source:'Aucun test fournisseur externe attesté dans cette session'},
    {title:'Compte marchand et formalités',status:'BLOQUÉ',risk:'CRITIQUE',detail:'La validation du compte marchand, du KYC/KYB, des frais, règlements et méthodes disponibles dépend du prestataire et du représentant habilité.',action:'Terminer les formalités et conserver les confirmations fournisseur dans le dossier opérationnel sécurisé.',source:'Intervention du responsable légal auprès de PayDunya'},
    {title:'Autorisation humaine finale du Live',status:'BLOQUÉ',risk:'CRITIQUE',detail:'Aucun mécanisme Live n’est activable depuis cette version. Une validation explicite reste nécessaire après revue du Go/No-Go.',action:'Après les contrôles finaux, décider séparément de l’activation Live et la réaliser dans la salle de contrôle sécurisée.',source:'Décision humaine; aucun basculement n’est fait par cette interface'},
  ];
  const paydunyaCriticalOpen=paydunyaChecks.filter(row=>row.risk==='CRITIQUE'&&row.status!=='VALIDÉ').length;
  const criticalOpen=rows.filter(row=>row.risk==='CRITIQUE'&&row.status!=='VALIDÉ').length;
  return <>
    <section className="panel readiness-summary" role="status" aria-live="polite"><div><span className="eyebrow">DÉCISION ACTUELLE</span><h2>{criticalOpen?'NO-GO · Préproduction non qualifiée':'À examiner'}</h2><p>{criticalOpen?`${criticalOpen} contrôles critiques restent bloqués ou sans preuve. Le service ne peut pas être déclaré prêt sur la base du seul état API.`:'Tous les contrôles critiques possèdent une preuve dans cette console.'}</p></div><span className="readiness-verdict" data-status={criticalOpen?'blocked':'validated'}>{criticalOpen?'NON PRÊT':'À VALIDER'}</span></section>
    <section className="panel readiness-note"><strong>Portée des résultats</strong><p>Les lignes portant la source « contrôle externe requis » ne sont pas exécutées par l’interface. Les contrôles live reflètent uniquement les réponses actuellement accessibles et leur date est affichée. Une configuration présente ne vaut pas une transaction, une restauration ou un test de bout en bout.</p></section>
    <section className="panel"><div className="section-heading"><div><span className="eyebrow">LIVE DÉSACTIVÉ</span><h2>Préparation du lancement PayDunya</h2></div><span className="readiness-verdict" data-status="blocked">{paydunyaCriticalOpen} blocage(s) critique(s)</span></div><p className="muted">Le tableau distingue les paramètres réellement lus par le backend des contrôles de code et des validations à réaliser par le responsable du compte marchand. L’interface ne bascule pas le mode de paiement.</p><div className="readiness-grid">{paydunyaChecks.map(row=><article className="readiness-card" key={row.title}><div className="readiness-card-head"><h3>{row.title}</h3><span className="readiness-status" data-status={row.status}>{row.status}</span></div><div className="readiness-meta"><span>Risque {row.risk.toLowerCase()}</span><span>{row.checkedAt?`Dernier événement ${formatDate(row.checkedAt)}`:'Pas de preuve runtime dans cette session'}</span></div><p>{row.detail}</p><p className="readiness-action"><strong>Étape suivante :</strong> {row.action}</p><small>Source : {row.source}</small></article>)}</div></section>
    <section className="readiness-grid" aria-label="Contrôles de préparation au lancement">{rows.map(row=><article className="readiness-card" key={row.title}><div className="readiness-card-head"><h3>{row.title}</h3><span className="readiness-status" data-status={row.status}>{row.status}</span></div><div className="readiness-meta"><span>Risque {row.risk.toLowerCase()}</span><span>{row.checkedAt?`Vérifié ${formatDate(row.checkedAt)}`:'Aucune vérification live dans cette console'}</span></div><p>{row.detail}</p><p className="readiness-action"><strong>Action corrective :</strong> {row.action}</p><small>Source : {row.source}</small></article>)}</section>
    {integrations.length>0&&<section className="panel"><h2>Derniers contrôles d’intégration de cette session</h2><div className="readiness-grid">{integrations.map(item=>{const check=checks[item.id];const status:ReadinessStatus=check?.status==='reachable'?'VALIDÉ':item.status==='not_implemented'?'BLOQUÉ':item.configured?'AVERTISSEMENT':'NON VÉRIFIÉ';return <article className="readiness-card" key={item.id}><div className="readiness-card-head"><h3>{item.name}</h3><span className="readiness-status" data-status={status}>{status}</span></div><p>{check?.message||item.details}</p><small>{check?`Contrôle live ${formatDate(check.checked_at)} · ${check.status}`:'Aucun test de connexion lancé dans cette session.'}</small></article>;})}</div></section>}
  </>;
}
function Metric({label,value,hint}:{label:string;value:string|number;hint:string}) { return <article className="metric"><span>{label}</span><strong>{value}</strong><small>{hint}</small></article>; }
function HealthItem({name,status,detail}:{name:string;status?:string;detail:string}) { return <div className="health-item"><span className="service-dot" data-status={status==='healthy'?'healthy':'unavailable'}/><div><strong>{name}</strong><small>{detail}</small></div><StatusBadge value={status||'inconnu'}/></div>; }
function IntegrationCard({item,result,checking,onCheck,twilioRecipient,onTwilioRecipientChange,twilioSending,onTwilioSend}:{item:Integration;result?:CheckResult;checking:boolean;onCheck:()=>void;twilioRecipient:string;onTwilioRecipientChange:(value:string)=>void;twilioSending:boolean;onTwilioSend:()=>void}) { const latest=result?{status:result.status,checked_at:result.checked_at,message:result.message}:item.last_check; const status=latest?.status||item.status; const tone=['connection_verified','reachable','operational'].includes(status)?'good':['degraded','configured','configured_not_checked','manual_review_required'].includes(status)?'warn':['not_configured','unavailable','not_implemented'].includes(status)?'bad':'neutral'; return <article className="panel integration-card"><div className="section-heading"><div><span className="eyebrow">{item.id.toUpperCase()}</span><h2>{item.name}</h2></div><span className={`status ${tone}`}>{statusLabel(status,item.configured)}</span></div><p>{item.details}</p><dl><div><dt>État de configuration</dt><dd>{item.configuration_source||'Aucun fournisseur configuré'}</dd></div>{item.environment&&<div><dt>Environnement</dt><dd>{item.environment}</dd></div>}<div><dt>Dernier contrôle</dt><dd>{latest?.checked_at?formatDate(latest.checked_at):'Aucun contrôle enregistré'}</dd></div></dl>{latest&&<p className="check-message">{latest.message}</p>}{item.test_available&&<button disabled={checking} onClick={onCheck}>{checking?'Vérification…':'Vérifier le service'}</button>}{item.id==='twilio_whatsapp'&&<div className="twilio-test"><label>Destinataire d’essai autorisé<input type="tel" inputMode="tel" placeholder="+226…" value={twilioRecipient} onChange={event=>onTwilioRecipientChange(event.target.value)}/></label><button disabled={twilioSending||!item.configured} onClick={onTwilioSend}>{twilioSending?'Envoi…':'Envoyer le message Sandbox fixe'}</button><small>Réservé au STAGING. Le numéro doit avoir rejoint le Sandbox Twilio. Aucun texte libre n’est envoyé.</small></div>}{item.history.length>0&&<details className="integration-history"><summary>Historique récent ({item.history.length})</summary><ul>{item.history.map((entry,index)=><li key={`${entry.checked_at}-${index}`}><strong>{statusLabel(entry.status,item.configured)}</strong> · {formatDate(entry.checked_at)}<br/><small>{entry.message}</small></li>)}</ul></details>}</article>; }
function StatusBadge({value}:{value:string}) { const kind=['healthy','reachable','active','verified','super_admin','admin'].includes(value)?'good':['pending','configured_not_checked','expired','suspended'].includes(value)?'warn':'neutral';return <span className={`status ${kind}`}>{value}</span>; }
function Empty({children}:{children:React.ReactNode}) { return <div className="empty">{children}</div>; }
function PlanSummary({plan,features}:{plan:Plan;features:Feature[]}) {
  const seats=plan.max_members===null?'non défini':`${plan.max_members} · propriétaire ${plan.owner_counts_toward_member_limit===true?'inclus':plan.owner_counts_toward_member_limit===false?'exclu':'non défini'}`;
  const unavailable=new Set(features.filter(feature=>feature.technical_status!=='available').map(feature=>feature.id));
  const enabled=Object.entries(plan.features).filter(([key,value])=>value&&!unavailable.has(key)).map(([key])=>key);
  return <article className="panel plan"><div><span className="eyebrow">{plan.code.toUpperCase()}</span><h2>{plan.label}</h2></div><p>{plan.monthly_price.toLocaleString('fr-FR')} FCFA / mois de base · {plan.billing_period==='annual'?'facturation annuelle à 10 mensualités':'mensuel ou annuel à 10 mensualités'} · {plan.active?'Active':'Inactive'}{plan.archived?' · Archivée':''}</p>{plan.promo_price!==null&&<p>Promotion : {plan.promo_price.toLocaleString('fr-FR')} FCFA/mois de base · le tarif annuel reste calculé à 10 mensualités.</p>}<p>Produits : {plan.max_products===0?'illimités':plan.max_products} · Opérations/mois : {plan.max_operations_month===0?'illimitées':plan.max_operations_month} · Créances ouvertes : {plan.max_open_credits===0?'illimitées':plan.max_open_credits}</p><p>Membres : {seats} · Historique : {plan.history_days} jours · Voix : {plan.features.voice_input ? 'incluse (minutes non mesurées)' : 'non incluse'}</p><small>Droits activés : {enabled.length?enabled.join(', '):'aucun'}</small></article>;
}

function PlanEditor({plan,features,onSave,canManageSeats,create=false}:{plan:Plan;features:Feature[];onSave:(plan:Plan)=>void;canManageSeats:boolean;create?:boolean}) {
  const [value,setValue]=useState(plan); useEffect(()=>setValue(plan),[plan]);
  const number=(key:'monthly_price'|'promo_price'|'sort_order'|'max_products'|'max_operations_month'|'max_open_credits'|'history_days'|'max_members',label:string)=><label>{label}<input type="number" min={key==='promo_price'||key==='max_members'?1:0} value={value[key]??''} onChange={event=>setValue({...value,[key]:(key==='promo_price'||key==='max_members')&&event.target.value===''?null:Number(event.target.value)})}/></label>;
  const dateValue=(value:string|null)=>value?new Date(value).toISOString().slice(0,16):'';
  return <article className="panel plan"><div><span className="eyebrow">{create?'NOUVELLE FORMULE':value.code.toUpperCase()}</span><h2>{create?'Créer une formule':value.label}</h2></div>{create&&<label>Code (lettres minuscules, chiffres, _ ou -)<input value={value.code} maxLength={24} pattern="[a-z0-9][a-z0-9_-]{1,23}" onChange={event=>setValue({...value,code:event.target.value})}/></label>}<label>Nom<input value={value.label} maxLength={60} onChange={event=>setValue({...value,label:event.target.value})}/></label><label>Description<textarea value={value.description} maxLength={500} onChange={event=>setValue({...value,description:event.target.value})}/></label><label>Période<select value={value.billing_period} onChange={event=>{const billing_period=event.target.value as Plan['billing_period'];setValue({...value,billing_period,period_months:billing_period==='annual'?12:1});}}><option value="monthly">Mensuelle</option><option value="annual">Annuelle</option></select></label>{number('monthly_price','Prix mensuel de base (FCFA)')}{number('promo_price','Prix mensuel promotionnel (FCFA)')}{value.billing_period==='annual'&&<p className="muted">Cette formule est payable annuellement : le total est calculé automatiquement à 10 mensualités pour 12 mois d’accès.</p>}{number('sort_order','Ordre d’affichage')}{number('max_products','Produits maximum (0 = illimité)')}{number('max_operations_month','Opérations par mois (0 = illimité)')}{number('max_open_credits','Crédits ouverts (0 = illimité)')}{canManageSeats?<>{number('max_members','Membres maximum') }<label>Le propriétaire compte dans ce quota ?<select value={value.owner_counts_toward_member_limit===null?'':String(value.owner_counts_toward_member_limit)} onChange={event=>setValue({...value,owner_counts_toward_member_limit:event.target.value===''?null:event.target.value==='true'})}><option value="">À configurer</option><option value="true">Oui</option><option value="false">Non</option></select></label></>:<p className="muted">Quota membres : {value.max_members??'non configuré'} · propriétaire {value.owner_counts_toward_member_limit===true?'inclus':value.owner_counts_toward_member_limit===false?'exclu':'non configuré'} · modification Super Administrateur uniquement.</p>}{number('history_days','Historique (jours)')}<p className="muted">La V2 proposait des quotas vocaux; la grille du 6 novembre ne les reprend pas. Aucun quota vocal n'est mesuré ni appliqué.</p><label>Début promotion<input type="datetime-local" value={dateValue(value.promo_starts_at)} onChange={event=>setValue({...value,promo_starts_at:event.target.value?new Date(event.target.value).toISOString():null})}/></label><label>Fin promotion<input type="datetime-local" value={dateValue(value.promo_ends_at)} onChange={event=>setValue({...value,promo_ends_at:event.target.value?new Date(event.target.value).toISOString():null})}/></label><label className="check"><input type="checkbox" checked={value.active} disabled={value.archived} onChange={event=>setValue({...value,active:event.target.checked})}/>Formule active</label>{!create&&<label className="check"><input type="checkbox" checked={value.archived} onChange={event=>setValue({...value,archived:event.target.checked,active:event.target.checked?false:value.active})}/>Archiver (masquer les nouvelles souscriptions)</label>}<details className="feature-editor"><summary>Droits et état technique ({features.length})</summary>{features.map(feature=><label className="feature-row" key={feature.id}><input type="checkbox" checked={feature.technical_status!=='available'?false:Boolean(value.features[feature.id])} disabled={feature.technical_status!=='available'} onChange={event=>setValue({...value,features:{...value.features,[feature.id]:event.target.checked}})}/><span><strong>{feature.description}</strong><small>{feature.id} · {feature.technical_status} · {feature.status_message}</small></span></label>)}</details><button onClick={()=>{if(window.confirm(`${create?'Créer':'Enregistrer'} la formule ${value.label} ?`))onSave(value);}}>{create?'Créer la formule':'Enregistrer les changements'}</button></article>;
}

const rootElement=document.getElementById('root');
if(!rootElement)throw new Error('CIME ADMIN root element is missing.');
if(!isPrivateAdminHost(window.location.hostname)) {
  const notice=document.createElement('main');
  notice.className='private-console-blocked';
  const heading=document.createElement('h1');
  heading.textContent='CIME ADMIN — console privée';
  const message=document.createElement('p');
  message.textContent='Cette console est réservée au poste du Super Administrateur et ne peut être ouverte que depuis localhost.';
  notice.append(heading,message);
  rootElement.replaceChildren(notice);
} else {
  createRoot(rootElement).render(<React.StrictMode><App/></React.StrictMode>);
}
