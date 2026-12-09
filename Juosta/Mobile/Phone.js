(() => {
  if (location.origin !== 'https://sandbox.juosta.app' || window.top !== window || window.__juostaPhone) return;
  window.__juostaPhone = true;
  const q = (selector, scope = document) => scope.querySelector(selector);
  const qa = (selector, scope = document) => Array.from(scope.querySelectorAll(selector));
  const el = (tag, className, text) => {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text) node.textContent = text;
    return node;
  };
  const icons = {
    home:'M3 11l9-8 9 8M5 10v10h5v-6h4v6h5V10',
    apps:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
    account:'M16 8a4 4 0 1 1-8 0 4 4 0 0 1 8 0M4 21v-2c0-6 16-6 16 0v2',
    chevron:'m9 5 7 7-7 7', search:'M16 10a6 6 0 1 1-12 0 6 6 0 0 1 12 0m-2 4 6 6',
    settings:'M3 6h18M3 12h18M3 18h18M8 3v6M15 9v6M9 15v6'
  };
  function icon(id) {
    const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg'),path=document.createElementNS(ns,'path');
    for(const [k,v] of Object.entries({viewBox:'0 0 24 24',fill:'none',stroke:'currentColor','stroke-width':'1.6','stroke-linecap':'round','stroke-linejoin':'round','aria-hidden':'true'})) svg.setAttribute(k,v);
    path.setAttribute('d',icons[id]);svg.append(path);return svg;
  }
  function btn(text,action,cls) {
    const b=el('button',cls,text);b.type='button';b.addEventListener('click',action);return b;
  }
  const device = window.webkit?.messageHandlers?.juostaDevice;
  const post = payload => device?.postMessage(payload);
  let panel='', dock,header,surface,sideRail, deviceState='', observedRoot, queued=false, appSignature='', faceSignature, lastFocus;
  let previousTab, lastSheet;
  const viewport = q('meta[name="viewport"]');
  const previousViewport = viewport?.content || 'width=device-width, initial-scale=1';
  function publishLayout(ready) {
    const color = ready ? getComputedStyle(header).backgroundColor : '';
    const rgb = color.match(/[0-9.]+/g)?.slice(0,3).map(Number);
    const lightBackground = rgb && (rgb[0]*0.299+rgb[1]*0.587+rgb[2]*0.114)>150;
    const surface = ready ? getComputedStyle(dock).backgroundColor : '';
    const ink = ready ? getComputedStyle(header).color : '';
    const mute = ready ? getComputedStyle(dock).color : '';
    const key = ready ? [color,surface,ink,mute].join('|') : 'exit';
    if(deviceState===key)return;
    deviceState=key;
    if(viewport)viewport.content=ready ? previousViewport.replace(/,?\s*viewport-fit=[^,]+/i,'')+', viewport-fit=cover' : previousViewport;
    post({action:ready?'ready':'exit',status:lightBackground?'dark':'light',rail:color,surface,ink,mute});
  }
  const settings=[['profile','Profile'],['preferences','Display Preferences'],['appearance','Appearance'],['contact','Contact Information'],['security','Security'],['applications','Applications'],['financial','Financial Accounts'],['data','Data Imports & Exports']];
  const modules = () => qa('#sidebar-apps button[data-act^="open-"]').map(source=>({
    source,id:source.dataset.act.slice(5),name:q('[lang="lt"]',source)?.textContent || source.textContent.trim(),
    detail:q('small',source)?.textContent || '',mark:q('svg',source)
  }));
  function openSetting(id) {
    closePanel(false);
    const profile=q('#nav [data-act="settings-profile"]');
    if(!profile) return;
    profile.click();
    if(id!=='profile') q('#account-dialog [data-act="settings-'+id+'"]')?.click();
  }
  function chooseApp(id) {
    closePanel(false);
    modules().find(m=>m.id===id)?.source.click();
  }
  function closePanel(focus=true) {
    panel='';surface.hidden=true; surface.replaceChildren();document.body.classList.remove('jp-present');
    const root=q('#root'); if(root)root.inert=false;
    updateDock();
    if(focus && lastFocus?.isConnected)lastFocus.focus();
  }
  function updateDock() {
    const active=panel || (q('.module-content')?'apps':'home');
    qa('button',dock).forEach(b=>{if(b.dataset.tab===active)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current')});
    if(active!==previousTab){
      previousTab=active;
      post({action:'tab',selected:active});
    }
  }
  function syncSheet() {
    const sheet=!!q('dialog[open]') || !!q('#river-ledger[data-jp-sheet]');
    if(lastSheet===sheet)return;
    lastSheet=sheet;
    post({action:'sheet',visible:String(sheet)});
  }
  function drawPanel() {
    surface.replaceChildren();
    const title=el('h1','jp-title',panel==='apps'?'Applications':'Account');
    title.tabIndex=-1;surface.append(title);
    if(panel==='apps'){
      const search=el('label','jp-search');const field=el('input');field.type='search';field.placeholder='Find an application';field.setAttribute('aria-label','Find an application');search.append(icon('search'),field);
      const grid=el('div','jp-grid'),empty=el('p','jp-empty');
      function filter(){
        const term=field.value.trim().toLocaleLowerCase();
        const visible=modules().filter(m=>(m.name+' '+m.detail).toLocaleLowerCase().includes(term));grid.replaceChildren();
        for(const m of visible){
          const b=btn('',()=>chooseApp(m.id),'jp-tile');
          const mark=el('span','jp-symbol');if(m.mark)mark.append(m.mark.cloneNode(true));
          const label=el('span','jp-app-label');
          label.append(el('b','',m.name),el('small','',m.detail));
          b.append(mark,label,icon('chevron'));grid.append(b);
        }
        empty.hidden=visible.length>0;empty.textContent=term?'No matching applications.':'Your connected applications will appear here.';
      }
      field.addEventListener('input',filter);filter();
      surface.append(search,grid,empty,btn('Manage Applications',()=>openSetting('applications'),'jp-manage'));
    } else {
      const identity=el('div','jp-identity'),avatar=q('#nav .avatar'),name=q('#nav .accountname');
      if(avatar)identity.append(avatar.cloneNode(true));identity.append(el('strong','',name?.textContent||'Your profile'));surface.append(identity);
      const list=el('div','jp-list');
      for(const [id,label] of settings){const b=btn(label,()=>openSetting(id),'jp-setting');b.append(icon('chevron'));list.append(b)}
      surface.append(list);
      const logout=q('#nav [data-act="logoff"]');if(logout)surface.append(btn('Log out',()=>{closePanel(false);logout.click()},'jp-manage'));
      const env=q('#nav .environment-switch');if(env){const a=el('a','jp-env',env.textContent.trim());a.href=env.href;surface.append(a)}
    }
    surface.scrollTop=0;
  }
  function showPanel(next) {
    if(!panel)lastFocus=document.activeElement;
    panel=next;surface.hidden=false;document.body.classList.add('jp-present');q('#root').inert=true;
    drawPanel();updateDock();q('h1',surface)?.focus({preventScroll:true});
  }
  function home(){closePanel(false);if(!q('.dashboard-hero'))q('#nav [data-act="dash"]')?.click();else window.scrollTo({top:0,behavior:'smooth'})}
  function selectTab(id) {
    if (!header || !document.body.classList.contains('jp-ready')) return;
    if (id==='home') home();
    if (id==='apps' || id==='account') showPanel(id);
  }
  window.__juostaSelectTab=selectTab;
  function publishBrand() {
    const source = q('#nav svg.logo') || q('#nav .logo svg');
    if (!source) return;
    const mark = q('.mark', source) || source;
    const bounds = mark.getBBox();
    if (!bounds.width || !bounds.height) return;
    const svg = source.cloneNode(true);
    svg.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
    svg.setAttribute('viewBox', [bounds.x, bounds.y, bounds.width, bounds.height].join(' '));
    svg.setAttribute('width', '78');
    svg.setAttribute('height', '78');
    svg.style.color = '#000';
    const image = new Image();
    image.onload = () => {
      const canvas = document.createElement('canvas');
      canvas.width = canvas.height = 78;
      const context = canvas.getContext('2d');
      if (!context) return;
      context.drawImage(image, 0, 0, 78, 78);
      post({action:'brand', image:canvas.toDataURL('image/png').split(',')[1]});
    };
    image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(new XMLSerializer().serializeToString(svg));
  }
  function buildChrome(){
    header=el('header','jp-header');const brand=btn('',home,'jp-brand');brand.setAttribute('aria-label','Mano Juosta');
    const original=q('#nav .logo');if(original)brand.append(original.cloneNode(true));else brand.textContent='juosta.';
    const back=btn('‹ Applications',()=>showPanel('apps'),'jp-back');
    header.append(brand,back);
    const avatar=btn('',()=>showPanel('account'),'jp-avatar');avatar.setAttribute('aria-label','Open account');header.append(avatar);
    dock=el('nav','jp-dock');dock.setAttribute('aria-label','iPhone navigation');
    for(const [id,label] of [['home','Mano Juosta'],['apps','Apps'],['account','Account']]){
      const b=btn('',()=>selectTab(id),'');b.dataset.tab=id;
      const mark = id === 'home' ? (q('#nav .logo')?.cloneNode(true) || el('span', 'jp-logo-fallback', 'j.')) : icon(id);
      b.append(mark,el('span','',label));dock.append(b);
    }
    surface=el('section','jp-surface');surface.hidden=true;surface.setAttribute('aria-label','Mano Juosta menu');
    sideRail=el('nav','jp-side');sideRail.setAttribute('aria-label','Connected applications');
    document.body.prepend(header);document.body.append(surface,sideRail,dock);
    publishBrand();
  }
  let settingsDialog, settingsSection = 'profile';
  function adaptSettings() {
    const dialog = q('#account-dialog[open]');
    if (!dialog) { settingsDialog = undefined; return; }
    if (settingsDialog !== dialog) {
      settingsDialog = dialog;
    }
    const selected = q('.settings-tree [aria-current="page"], .settings-tree [aria-selected="true"], .settings-tree .section-link.active', dialog);
    const section = selected?.dataset.act?.replace('settings-', '') || settingsSection;
    const layout = q('.settings-layout', dialog);
    const tree = q('.settings-tree', dialog);
    if (tree) {
      let picker = q('.jp-settings-picker', layout || dialog);
      if (!picker) {
        picker = el('label', 'jp-settings-picker');
        picker.append(el('span', '', 'Settings section'));
        const select = el('select');
        select.setAttribute('aria-label', 'Settings section');
        select.addEventListener('change', () => {
          settingsSection = select.value.replace('settings-', '');
          qa('.settings-tree [data-act]', dialog).find(button => button.dataset.act === select.value)?.click();
          q('.jp-settings-scroll', dialog)?.scrollTo({top:0});
          schedule();
        });
        picker.append(select);
        tree.before(picker);
      }
      const select = q('select', picker);
      const links = qa('[data-act^="settings-"]', tree);
      const signature = JSON.stringify(links.map(link => [link.dataset.act, link.textContent.trim()]));
      if (select.dataset.signature !== signature) {
        select.replaceChildren(...links.map(link => {
          const option = el('option', '', link.textContent.trim());
          option.value = link.dataset.act;
          return option;
        }));
        select.dataset.signature = signature;
      }
      select.value = 'settings-' + section;
      tree.classList.add('jp-settings-original-tree');
    }
    const content = layout && Array.from(layout.children).find(node => !node.matches('.settings-tree, .jp-settings-picker'));
    if (device && content) {
      let controls = q('.jp-device-settings', dialog);
      if (!controls) {
        controls = el('section', 'jp-device-settings jp-list');
        content.append(controls);
      }
      const action = section === 'appearance' ? 'app-icon' : section === 'security' ? 'manage' : '';
      if (controls.dataset.action !== action) {
        controls.dataset.action = action;
        controls.replaceChildren();
        if (action) {
          const button = btn(action === 'app-icon' ? 'App icon' : 'Device unlock · Face ID / Touch ID',
            () => post({action}), 'jp-setting');
          button.append(icon('chevron'));
          controls.append(button);
        }
      }
      controls.hidden = !action;
    }
    const buttons = qa('button:not(.jp-settings-toolbar button)', dialog);
    const save = buttons.find(button => /^save changes$/i.test(button.textContent.trim()));
    const cancel = buttons.find(button => /^cancel$/i.test(button.textContent.trim()));
    if (cancel) {
      // Cancel already provides a labeled dismissal action.
      for (const button of buttons) {
        const text = button.textContent.trim();
        const label = button.getAttribute('aria-label') || button.getAttribute('title') || '';
        if (/^[×✕✖x]$/i.test(text) || /^close(?: settings)?$/i.test(label)) {
          button.classList.add('jp-settings-close');
        }
      }
    }
    if (save && cancel) {
      dialog.classList.add('jp-settings-dialog');
      let scroll = q(':scope > .jp-settings-scroll', dialog);
      if (!scroll) {
        scroll = el('div', 'jp-settings-scroll');
        dialog.prepend(scroll);
      }
      // The original form and its handlers stay together inside the scrolling region.
      for (const child of Array.from(dialog.children)) {
        if (child !== scroll && !child.matches('.jp-settings-toolbar')) scroll.append(child);
      }
      let toolbar = q(':scope > .jp-settings-toolbar', dialog);
      if (!toolbar) {
        toolbar = el('div', 'jp-settings-toolbar');
        toolbar.setAttribute('role', 'group');
        toolbar.setAttribute('aria-label', 'Settings actions');
        const dismiss = btn('Cancel', () => toolbar.cancelSource?.click(), 'jp-settings-cancel');
        const commit = btn('Save Changes', () => toolbar.saveSource?.click(), 'jp-settings-save');
        toolbar.append(dismiss, commit);
        dialog.append(toolbar);
      }
      toolbar.cancelSource = cancel;
      toolbar.saveSource = save;
      const cancelProxy = q('.jp-settings-cancel', toolbar), saveProxy = q('.jp-settings-save', toolbar);
      if (cancelProxy.disabled !== cancel.disabled) cancelProxy.disabled = cancel.disabled;
      if (saveProxy.disabled !== save.disabled) saveProxy.disabled = save.disabled;
      // Proxy clicks preserve the website's validation, save and cancel behavior.
      cancel.classList.add('jp-settings-original-action');
      save.classList.add('jp-settings-original-action');
    }
  }
  document.addEventListener('click', event => {
    const action = event.target.closest('[data-act^="settings-"]')?.dataset.act;
    if (action) {
      settingsSection = action.slice('settings-'.length);
      schedule();
    }
  });
  function refresh(){
    queued=false;
    const root=q('#root'),ready=!!(root&&q('.shell #sidebar-apps',root)&&q('.content',root));
    if(root && root!==observedRoot){ observedRoot=root; observer.observe(root,{childList:true,subtree:true}) }
    if(!ready){
      document.body.classList.remove('jp-ready');
      if(deviceState)publishLayout(false);
      if(panel)closePanel(false);
      previousTab=lastSheet=undefined;
      return;
    }
    if(!header)buildChrome();
    document.body.classList.add('jp-ready');
    document.body.classList.toggle('jp-native-tabs',!!device);
    document.body.classList.toggle('jp-in-module',!!q('.module-content',root));
    const pages=q('.modulebar .module-pages',root);
    if(pages && !pages.parentElement.matches('.jp-module-menu') && pages.querySelectorAll('a').length>1){
      const menu=el('details','jp-module-menu');
      menu.append(el('summary','',pages.querySelector('[aria-current="page"]')?.textContent?.trim() || 'Sections'));
      pages.before(menu);
      menu.append(pages);
      pages.addEventListener('click',()=>{menu.open=false});
    }
    const river=q('#river-ledger',root);
    if(river)window.__juostaAdaptRiver?.(river,syncSheet);
    const face=q('#nav .avatar'),sig=face?.innerHTML||'';
    if(faceSignature!==sig){faceSignature=sig;const target=q('.jp-avatar',header);target.replaceChildren(face?face.cloneNode(true):icon('account'))}
    const apps=modules(),sigApps=JSON.stringify(apps.map(({id,name,detail})=>[id,name,detail]));
    if(panel==='apps'&&sigApps!==appSignature)drawPanel();
    if(appSignature!==sigApps){
      sideRail.replaceChildren(el('h2','','Applications'));
      for(const m of apps){const b=btn('',()=>chooseApp(m.id),'jp-side-app');
        if(m.mark)b.append(m.mark.cloneNode(true));b.append(el('span','',m.name));sideRail.append(b)}
    }
    publishLayout(true);
    syncSheet();
    adaptSettings();
    appSignature=sigApps;
    const hero=q('.dashboard-hero');
    if(hero && !q('.jp-quick',root)){
      const quick=el('nav','jp-quick');quick.setAttribute('aria-label','Quick access');
      const features=[['oras','Flight Log','/oras/flight-log'],['river','Cash Journal','/upe/journal'],['source','Calendar','/saltinis/calendar']];
      for(const [id,label,path] of features){const m=apps.find(item=>item.id===id);if(!m)continue;
        const a=el('a','jp-shortcut workspace-home');a.href=path;if(m.mark)a.append(m.mark.cloneNode(true));a.append(el('span','',label));quick.append(a)}
      if(quick.childElementCount)hero.closest('.hero-wrap')?.after(quick);
    }
    updateDock();
  }
  function schedule(){if(!queued){queued=true;requestAnimationFrame(refresh)}}
  const observer=new MutationObserver(schedule);
  observer.observe(document.body,{childList:true,attributes:true,attributeFilter:['style','data-theme','data-mode','data-palette']});
  new MutationObserver(() => { syncSheet(); schedule(); }).observe(document.body,{childList:true,attributes:true,attributeFilter:['open','disabled'],subtree:true});
  window.addEventListener('pageshow',schedule);window.addEventListener('hashchange',()=>{if(panel)closePanel(false);schedule()});
  document.addEventListener('keydown',e=>{if(e.key==='Escape'&&panel)closePanel()});
  refresh();
})();
