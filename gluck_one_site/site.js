const toggle=document.querySelector('.nav-toggle');
const nav=document.querySelector('#main-nav');
toggle?.addEventListener('click',()=>{const open=nav.classList.toggle('open');toggle.setAttribute('aria-expanded',String(open));});
const siteRoot=new URL('.',document.currentScript?.src||window.location.href);
const siteConfigPromise=fetch(new URL('site-config.json',siteRoot),{cache:'no-store'})
  .then(response=>response.ok?response.json():{})
  .catch(()=>({}));

async function loadSiteConfig(){
  const config=await siteConfigPromise;
  document.querySelectorAll('[data-site-config]').forEach(element=>{
    const value=config[element.dataset.siteConfig];
    if(typeof value==='string'&&value.trim())element.textContent=value;
  });
  if(typeof config.releaseManifest==='string'&&config.releaseManifest.trim()){
    document.querySelectorAll('[data-release-manifest]').forEach(element=>{
      element.dataset.releaseManifest=new URL(config.releaseManifest,siteRoot).href;
    });
  }
}

// Small, dependency-free renderer for the checked-in Markdown legal drafts.
// All source text is inserted via textContent to avoid interpreting HTML.
async function renderDraft(targetId, sourceUrl){
  const target=document.getElementById(targetId);
  if(!target)return;
  try{
    const response=await fetch(sourceUrl,{cache:'no-store'});
    if(!response.ok)throw new Error('document unavailable');
    const config=await siteConfigPromise;
    const placeholders={
      publisherName:config.publisherName||'[éditeur à configurer]',
      publisherCapacity:config.publisherCapacity||'[capacité à confirmer]',
      publisherAddress:config.publisherAddress||'[adresse à compléter]',
      publisherEmail:config.publisherEmail||'[coordonnées à compléter]'
    };
    let markdown=await response.text();
    for(const [key,value] of Object.entries(placeholders))
      markdown=markdown.split('[['+key+']]').join(value);
    const lines=markdown.split(/\r?\n/);
    let list=null;
    for(const line of lines){
      if(!line.trim()){list=null;continue;}
      const heading=line.match(/^(#{1,3})\s+(.*)$/);
      if(heading){list=null;const h=document.createElement(`h${heading[1].length}`);h.textContent=heading[2];target.append(h);continue;}
      if(/^>\s?/.test(line)){list=null;const block=document.createElement('blockquote');block.textContent=line.replace(/^>\s?/,'');target.append(block);continue;}
      if(/^---+$/.test(line.trim())){list=null;target.append(document.createElement('hr'));continue;}
      if(/^[-*]\s+/.test(line)){if(!list){list=document.createElement('ul');target.append(list);}const item=document.createElement('li');item.textContent=line.replace(/^[-*]\s+/,'');list.append(item);continue;}
      if(/^\|/.test(line))continue;
      list=null;const paragraph=document.createElement('p');paragraph.textContent=line.replace(/\*\*(.*?)\*\*/g,'$1').replace(/`([^`]+)`/g,'$1');target.append(paragraph);
    }
  }catch(_){target.textContent='Le document ne peut pas être chargé dans cet aperçu. Consultez le fichier Markdown joint à la préproduction.';}
}

async function renderPublishedDownloads(target){
  const status=document.getElementById('release-status');
  try{
    const response=await fetch(target.dataset.releaseManifest,{cache:'no-store'});
    if(!response.ok)throw new Error('release manifest unavailable');
    const manifest=await response.json();
    let published=0;
    for(const item of Array.isArray(manifest.downloads)?manifest.downloads:[]){
      const card=Array.from(target.querySelectorAll('[data-platform]'))
        .find(element=>element.dataset.platform===item.platform);
      if(!card)continue;
      const release=window.GluckOneDownloads?.validatePublishedDownload(item,window.location.origin);
      if(!release)continue;

      const action=card.querySelector('.release-action');
      const link=document.createElement('a');
      link.className='button primary release-action';
      link.href=release.url;
      link.target='_blank';
      link.rel='noopener noreferrer';
      link.textContent='Télécharger '+item.label+' '+item.version;
      action?.replaceWith(link);

      const details=card.querySelector('.release-meta');
      if(details){
        details.textContent='Version '+item.version+' · '+item.fileName+' · signature vérifiée · SHA-256 : ';
        const hash=document.createElement('code');
        hash.textContent=item.sha256.toUpperCase();
        details.append(hash);
        if(typeof item.minimumVersion==='string'&&item.minimumVersion.trim())
          details.append(document.createTextNode(' · minimum : '+item.minimumVersion));
        if(Array.isArray(item.architectures)&&item.architectures.length)
          details.append(document.createTextNode(' · architectures : '+item.architectures.join(', ')));
      }
      published++;
    }
    if(published&&status)status.textContent='Des versions vérifiées sont disponibles. Téléchargez uniquement depuis les liens de cette page et contrôlez leur empreinte SHA-256.';
  }catch(_){
    if(status)status.textContent='Le catalogue de versions ne peut pas être chargé. Aucun ancien build de développement n’est proposé.';
  }
}

document.addEventListener('DOMContentLoaded',()=>{
  loadSiteConfig();
  document.querySelectorAll('[data-draft]').forEach(element=>
    renderDraft(element.id,element.dataset.draft));
  document.querySelectorAll('[data-release-manifest]').forEach(renderPublishedDownloads);
});
