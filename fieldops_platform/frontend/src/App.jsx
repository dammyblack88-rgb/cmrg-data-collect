import React,{useEffect,useRef,useState}from'react';
import{QRCodeSVG}from'qrcode.react';
import {evaluateXls,isRelevant,validateField,calculateFields,truth} from './xlsformEngine.js';
import {captureGpsPosition} from './gpsCapture.js';
import {activeDurationSeconds as getActiveDurationSeconds} from './interviewClock.js';
import {clearGpsAnswers,needsManualCorrection} from './submissionRecovery.js';
import {fromQuestionnaireSchema,moveQuestion,parseChoiceLines,parseChoiceTranslationLines,parseTranslationLines,toQuestionnaireSchema} from './questionnaireBuilder.js';
import{queueMedia,getQueuedMedia,removeQueuedMedia,markQueuedMediaUploaded,clearQueuedMedia,migrateQueuedMedia,hasUnownedLegacyMedia}from'./offlineMedia.js';
import {cleanupInterviewMedia,getOfflineMediaIds,uploadQueuedMedia} from './mediaSync.js';
import{getOfflineAccountScope,readOfflineRecords,writeOfflineRecords,readCachedForms,writeCachedForms,hasUnscopedLegacyData}from'./offlineStore.js';
import{completeOfflineMigration,hasOfflineEncryption,readOfflineJson,unlockOfflineEncryption,writeOfflineJson}from'./offlineCrypto.js';
import { offlinePassphraseVault } from './offlineKeyVault.js';
import MarketingLandingPage from './MarketingLandingPage.jsx';
import AuthPage from './AuthPage.jsx';
import AccessRequestManager from './AccessRequestManager.jsx';
import StaffDirectoryManager from './StaffDirectoryManager.jsx';
import StaffInvitationAccept from './StaffInvitationAccept.jsx';
import AssignmentInstructions from './AssignmentInstructions.jsx';
import IntroSplash from './IntroSplash.jsx';
import SituationRoom from './SituationRoom.jsx';
import FieldIncidentReport from './FieldIncidentReport.jsx';
import ExportCenter from './ExportCenter.jsx';
import AnalysisCenter from './AnalysisCenter.jsx';
import ProjectOperationsPanel from './ProjectOperationsPanel.jsx';
import OfflineKeySettings from './OfflineKeySettings.jsx';
import HelpAssistant from './HelpAssistant.jsx';
import CmrgBrandLogo from './CmrgBrandLogo.jsx';
import FieldGuide from './FieldGuide.jsx';
const API=import.meta.env.VITE_API_URL ?? '';
const WS_API=API?API.replace(/^http/,'ws'):(window.location.protocol==='https:'?'wss://':'ws://')+window.location.host;
let lastUserActivityAt=Date.now();
if(typeof window!=='undefined'){
 ['pointerdown','keydown','touchstart','wheel','click'].forEach(eventName=>window.addEventListener(eventName,()=>{lastUserActivityAt=Date.now()},{passive:true}));
}
const token=()=>localStorage.getItem('field_token')||sessionStorage.getItem('field_token');
const csrfToken=()=>document.cookie.split('; ').find(value=>value.startsWith('cmrg_csrf='))?.slice('cmrg_csrf='.length)||'';
async function api(path,options={}){const{responseType,...fetchOptions}=options;const method=(options.method||'GET').toUpperCase();const csrf=csrfToken();const headers={'X-CMRG-Client':'web','X-CMRG-User-Activity':String(lastUserActivityAt),...(options.body instanceof FormData?{}:{'Content-Type':'application/json'}),...(token()?{Authorization:'Bearer '+token()}:{}) ,...(csrf&&['POST','PUT','PATCH','DELETE'].includes(method)?{'X-CSRF-Token':decodeURIComponent(csrf)}:{})};const r=await fetch(API+path,{...fetchOptions,credentials:'include',headers:{...headers,...options.headers}});if(!r.ok){let m='Request failed';try{const body=await r.json(),detail=body.detail;m=typeof detail==='string'?detail:detail?.message||detail?.errors?.join(' · ')||m}catch{}const error=Error(m);error.status=r.status;throw error}return r.status===204?null:responseType==='blob'?r.blob():r.json()}
const demo={fields:[{name:'respondent_name',label:'Respondent name',type:'text',required:true},{name:'age',label:'Age',type:'number',required:true},{name:'consent',label:'Consent',type:'select',required:true,choices:[{value:'yes',label:'Yes'},{value:'no',label:'No'}]}],groups:[]};
const builderQuestionTypes=[
 ['text','Short text'],
 ['number','Number'],
 ['select','Single choice'],
 ['select_multiple','Multiple choice'],
 ['date','Date'],
 ['time','Time'],
 ['datetime','Date and time'],
 ['gps','GPS location'],
 ['photo','Photograph'],
 ['audio','Audio recording'],
 ['video','Video'],
 ['signature','Signature'],
 ['file','File'],
 ['note','Interviewer instruction'],
];
const questionnaireAiProviders=[
 ['local','Built-in Smart Generator (Free)'],
 ['gemini','Google AI Studio (Gemini)'],
 ['groq','Groq Cloud (Llama / Mixtral)'],
 ['openai','OpenAI (ChatGPT)'],
 ['custom','Custom OpenAI-compatible endpoint'],
];
const questionnaireAiDefaultModels={local:'',gemini:'gemini-2.0-flash',groq:'llama-3.3-70b-versatile',openai:'gpt-4o-mini',custom:''};
export default function App(){
 const syncLock=useRef(false);
 const builderQuestionSequence=useRef(3);
 const builderSectionSequence=useRef(0);
 const persistQueue=useRef(Promise.resolve());
 const pendingOfflinePassphrase=useRef(null);
 const[themeMode,setThemeMode]=useState(()=>{try{return localStorage.getItem('cmrg-ui-theme')==='dark'?'dark':'light'}catch{return'light'}});
 const[showFieldGuide,setShowFieldGuide]=useState(false);
 const activeDurationRef=useRef(0),activeSinceRef=useRef(null);
 const[situationRefreshKey,setSituationRefreshKey]=useState(0);
 const[authMessage,setAuthMessage]=useState(''),[recoveryToken,setRecoveryToken]=useState('');
 const[mfaChallenge,setMfaChallenge]=useState(''),[mfaCode,setMfaCode]=useState('');
 const[adminIdleWarning,setAdminIdleWarning]=useState(false);
 const[staffInvitationToken,setStaffInvitationToken]=useState('');
 const[teamDepartment,setTeamDepartment]=useState('Field Operations');
 const[assignments,setAssignments]=useState([]),[projectTeamDirectory,setProjectTeamDirectory]=useState([]),[selectedProjectId,setSelectedProjectId]=useState(''),[assignmentFormId,setAssignmentFormId]=useState(''),[assignmentUserId,setAssignmentUserId]=useState(''),[assignmentTarget,setAssignmentTarget]=useState(''),[assignmentDueAt,setAssignmentDueAt]=useState('');
 const[submissions,setSubmissions]=useState([]),[submissionOffset,setSubmissionOffset]=useState(0),[hasMoreSubmissions,setHasMoreSubmissions]=useState(false),[loadingSubmissions,setLoadingSubmissions]=useState(false),[reviewNotes,setReviewNotes]=useState({});
 const[editingFormId,setEditingFormId]=useState(null),[formVersions,setFormVersions]=useState([]);
 const[user,setUser]=useState(null),[authRevision,setAuthRevision]=useState(0),[showAuth,setShowAuth]=useState(false),[mode,setMode]=useState('login'),[email,setEmail]=useState(''),[password,setPassword]=useState(''),[fullName,setFullName]=useState(''),[orgName,setOrgName]=useState(''),[slug,setSlug]=useState(''),[phone,setPhone]=useState(''),[bootstrapToken,setBootstrapToken]=useState(''),[inviteCode,setInviteCode]=useState(''),[joinCode,setJoinCode]=useState(''),[requestedRole,setRequestedRole]=useState('Enumerator');
 const[offlineKey,setOfflineKey]=useState(null),[offlineKeyScope,setOfflineKeyScope]=useState(null),[offlineMigrationPending,setOfflineMigrationPending]=useState(false),[offlinePassphrase,setOfflinePassphrase]=useState(''),[offlinePassphraseConfirm,setOfflinePassphraseConfirm]=useState(''),[offlineUnlockError,setOfflineUnlockError]=useState(''),[offlineUnlocking,setOfflineUnlocking]=useState(false),[offlineOnly,setOfflineOnly]=useState(false);
 const[offlineKeySetup,setOfflineKeySetup]=useState('idle'),[offlineKeySetupError,setOfflineKeySetupError]=useState(''),[offlineKeyRetry,setOfflineKeyRetry]=useState(0);
 const[forms,setForms]=useState([]),[projects,setProjects]=useState([]),[projectName,setProjectName]=useState(''),[projectDescription,setProjectDescription]=useState(''),[projectStatus,setProjectStatus]=useState('draft'),[projectClientName,setProjectClientName]=useState(''),[projectClientOrganization,setProjectClientOrganization]=useState(''),[projectClientContact,setProjectClientContact]=useState(''),[projectObjectives,setProjectObjectives]=useState(''),[projectStartDate,setProjectStartDate]=useState(''),[projectEndDate,setProjectEndDate]=useState(''),[tab,setTab]=useState('home'),[error,setError]=useState(''),[notice,setNotice]=useState(''),[gps,setGps]=useState(null),[locations,setLocations]=useState([]),[selected,setSelected]=useState(null),[answers,setAnswers]=useState({}),[interviewStartedAt,setInterviewStartedAt]=useState(null),[activeDuration,setActiveDuration]=useState(0),[drafts,setDrafts]=useState([]),[finals,setFinals]=useState([]),[dataScopeReady,setDataScopeReady]=useState(null),[scopeLoadError,setScopeLoadError]=useState(''),[title,setTitle]=useState('New questionnaire'),[builderFields,setBuilderFields]=useState([{_builderId:'builder-question-0',sectionId:'',name:'respondent_name',label:'Respondent name',type:'text',required:true,choices:[]},{_builderId:'builder-question-1',sectionId:'',name:'age',label:'Age',type:'number',required:true,choices:[]},{_builderId:'builder-question-2',sectionId:'',name:'consent',label:'Do you consent to this interview?',type:'select',required:true,choices:[{label:'Yes',value:'yes'},{label:'No',value:'no'}]}]),[schemaText,setSchemaText]=useState(JSON.stringify(demo,null,2)),[menu,setMenu]=useState(false),[adminUsers,setAdminUsers]=useState([]),[odkStatus,setOdkStatus]=useState(null),[watchData,setWatchData]=useState(null),[batteryLevel,setBatteryLevel]=useState(null),[otpCode,setOtpCode]=useState(''),[otpSent,setOtpSent]=useState(false),[phoneVerified,setPhoneVerified]=useState(false),[teamName,setTeamName]=useState(''),[teamEmail,setTeamEmail]=useState(''),[teamPhone,setTeamPhone]=useState(''),[teamPassword,setTeamPassword]=useState(''),[teamRole,setTeamRole]=useState('enumerator'),[currentPassword,setCurrentPassword]=useState(''),[newPassword,setNewPassword]=useState(''),[brandName,setBrandName]=useState(''),[brandColor,setBrandColor]=useState('#F04E45'),[brandLogo,setBrandLogo]=useState('');
 const[builderSections,setBuilderSections]=useState([]),[builderSectionLabel,setBuilderSectionLabel]=useState(''),[draggedBuilderQuestion,setDraggedBuilderQuestion]=useState(null),[interviewLanguage,setInterviewLanguage]=useState(null),[builderDefaultLanguage,setBuilderDefaultLanguage]=useState(''),[previewSchema,setPreviewSchema]=useState(null),[previewAnswers,setPreviewAnswers]=useState({});
 const[countryAccess,setCountryAccess]=useState({enabled:false,mode:'allow',countries:['NG'],available_countries:[],trusted_proxy_configured:false,country_header:'CF-IPCountry',emergency_bypass_active:false,exceptions:[]}),[countryExceptionUserId,setCountryExceptionUserId]=useState(''),[countryExceptionExpiresAt,setCountryExceptionExpiresAt]=useState(''),[countryExceptionReason,setCountryExceptionReason]=useState('');
 const[totpEnabled,setTotpEnabled]=useState(false),[totpSetup,setTotpSetup]=useState(null),[totpRecoveryCodes,setTotpRecoveryCodes]=useState([]),[totpCurrentPassword,setTotpCurrentPassword]=useState(''),[totpCode,setTotpCode]=useState(''),[adminAuditRows,setAdminAuditRows]=useState([]);
 const[questionnaireDrafts,setQuestionnaireDrafts]=useState([]),[editingQuestionnaireDraftId,setEditingQuestionnaireDraftId]=useState(null),[questionnaireReviewNote,setQuestionnaireReviewNote]=useState(''),[questionnaireBrief,setQuestionnaireBrief]=useState(''),[generatingQuestionnaire,setGeneratingQuestionnaire]=useState(false);
 const[questionnaireAiProvider,setQuestionnaireAiProvider]=useState({provider:'local',model:'',base_url:'',has_api_key:false,masked_api_key:'',key_source:'',custom_endpoint_editable:false}),[questionnaireAiApiKey,setQuestionnaireAiApiKey]=useState(''),[loadingQuestionnaireAiProvider,setLoadingQuestionnaireAiProvider]=useState(false),[savingQuestionnaireAiProvider,setSavingQuestionnaireAiProvider]=useState(false),[testingQuestionnaireAiProvider,setTestingQuestionnaireAiProvider]=useState(false);
 const accountScope=user?getOfflineAccountScope(user):null;
 const isResearcher=user?.role==='researcher';
 const canConfigureQuestionnaireAi=['researcher','org_admin','super_admin','platform_admin'].includes(user?.role);
 const canEditSelectedQuestionnaireAi=questionnaireAiProvider.provider!=='custom'||questionnaireAiProvider.custom_endpoint_editable;
 const brand=user?.organization?.brand||{name:'CMRG DATA COLLECT',primary:'#F04E45',background:'#F4F6F8'};
 useEffect(()=>{if(isResearcher){setTab('admin');setTitle('New questionnaire');setBuilderFields([{_builderId:'researcher-question-0',sectionId:'',label:'',type:'text',required:true,choices:[]}]);setBuilderSections([]);setEditingQuestionnaireDraftId(null)}},[user?.id,isResearcher]);
 const countryDisplayNames=typeof Intl.DisplayNames==='function'?new Intl.DisplayNames(['en'],{type:'region'}):null;
 const countryLabel=code=>countryDisplayNames?.of(code)||code;
 useEffect(()=>{document.documentElement.dataset.cmrgTheme=themeMode;try{localStorage.setItem('cmrg-ui-theme',themeMode)}catch(error){setNotice(`Appearance changed, but this browser could not save the preference: ${error.message}`)}},[themeMode]);
 useEffect(()=>{const onThemeChange=event=>{if(event.detail==='light'||event.detail==='dark')setThemeMode(event.detail)};window.addEventListener('cmrg-theme-change',onThemeChange);return()=>window.removeEventListener('cmrg-theme-change',onThemeChange)},[]);
 const toggleThemeMode=()=>setThemeMode(value=>value==='dark'?'light':'dark');
 const [gpsError,setGpsError]=useState('');
 const persist=(d,f)=>{
  const scope=accountScope,key=offlineKey;
  if(scopeLoadError||!key||offlineKeyScope!==scope)return Promise.resolve(false);
  const operation=persistQueue.current.then(async()=>{
   await writeOfflineRecords(localStorage,scope,d,f,key);
   if(accountScope===scope&&offlineKeyScope===scope){setDrafts(d);setFinals(f)}
   return true;
  }).catch(e=>{if(accountScope===scope)setError(`Could not save this account's encrypted offline records: ${e.message}`);return false});
  persistQueue.current=operation.then(()=>undefined);
  return operation;
 };
 const refresh=async()=>{if(!user||!offlineKey||offlineKeyScope!==accountScope)return;const scope=accountScope;if(offlineOnly){try{const cached=await readCachedForms(localStorage,scope,offlineKey,false);setForms(cached);if(cached.length)setNotice('Showing encrypted questionnaires downloaded for this account while offline')}catch(error){setError(error.message)}return}try{const latest=await api('/api/forms');setForms(latest);try{await writeCachedForms(localStorage,scope,latest,offlineKey)}catch(e){setError(`Questionnaires loaded but could not be encrypted for offline use: ${e.message}`)}}catch(e){if(e.status===401||e.status===403){setError(e.message);return}try{const cached=await readCachedForms(localStorage,scope,offlineKey,false);if(cached.length){setForms(cached);setNotice('Showing encrypted questionnaires downloaded for this account while offline')}else setError(e.message)}catch(storageError){setForms([]);setError(storageError.message)}}};
 const loadSubmissions=async(reset=false)=>{
  if(loadingSubmissions)return;
  const offset=reset?0:submissionOffset;
  setLoadingSubmissions(true);
  try{
   const page=await api(`/api/submissions?offset=${offset}&limit=100`);
   setSubmissions(old=>reset?page:[...old,...page]);
   setSubmissionOffset(offset+page.length);
   setHasMoreSubmissions(page.length===100);
  }catch(err){setError(`Could not load submissions: ${err.message}`)}
  finally{setLoadingSubmissions(false)}
 };
 const reviewSubmission=async(submission,status)=>{
  try{
   const result=await api(`/api/submissions/${submission.id}/review`,{
    method:'POST',
    body:JSON.stringify({status,note:reviewNotes[submission.id]||''}),
   });
   setSubmissions(old=>old.map(item=>item.id===submission.id?{
    ...item,review_status:result.review_status,review_note:result.review_note,
   }:item));
   setNotice(`Submission #${submission.id} marked ${result.review_status.replace('_',' ')}`);
  }catch(err){setError(`Could not review submission #${submission.id}: ${err.message}`)}
 };
 useEffect(()=>{
  const params=new URLSearchParams(window.location.search);
  const staffInvitation=params.get('staff_invitation');
  const verificationToken=params.get('access_verification');
  const resetToken=params.get('password_reset');
  if(staffInvitation){
   setStaffInvitationToken(staffInvitation);setShowAuth(true);
   window.history.replaceState({},'',window.location.pathname);
  }else if(verificationToken){
   setShowAuth(true);setMode('verify');
   window.history.replaceState({},'',window.location.pathname);
   api('/api/auth/access-requests/verify',{method:'POST',body:JSON.stringify({token:verificationToken})})
    .then(result=>{setAuthMessage(result.message);setMode('login')})
    .catch(error=>{setError(error.message);setMode('login')});
  }else if(resetToken){
   setShowAuth(true);setMode('reset');setRecoveryToken(resetToken);
   window.history.replaceState({},'',window.location.pathname);
  }
  if(localStorage.getItem('cmrg_signed_out')!=='1')api('/api/me').then(profile=>{rememberOfflineScope(profile);setOfflineOnly(false);setUser(profile)}).catch(error=>{if(error.status===401||error.status===403){localStorage.removeItem('field_token');sessionStorage.removeItem('field_token')}try{const scope=JSON.parse(localStorage.getItem('cmrg:last-offline-scope')||'null');if(!Number.isInteger(scope?.userId)||!Number.isInteger(scope?.organizationId))throw new Error('No account is available for offline unlock. Sign in while connected once before using offline collection.');setOfflineOnly(true);setUser({id:scope.userId,role:'enumerator',name:'Offline user',_offlineStub:true,tracking_enabled:false,organization:{id:scope.organizationId,name:'Offline workspace'}})}catch(restoreError){setShowAuth(true);setMode('login');setError(restoreError.message)}});
 },[]);
 useEffect(()=>{
  if(!user||!accountScope||(offlineKey&&offlineKeyScope===accountScope))return;
  let active=true;
  setOfflineKeySetup('checking');setOfflineKeySetupError('');
  (async()=>{
   const configured=hasOfflineEncryption(localStorage,accountScope);
   const saved=await offlinePassphraseVault.read(accountScope);
   if(saved){
    const result=await unlockOfflineEncryption(localStorage,accountScope,saved);
    if(active){setOfflineMigrationPending(result.needsMigration);setOfflineKeyScope(accountScope);setOfflineKey(result.key);setOfflineKeySetup('ready')}
    return;
   }
   if(configured){if(active)setOfflineKeySetup('prompt');return}
   const generated=await offlinePassphraseVault.getOrCreate(accountScope);
   const result=await unlockOfflineEncryption(localStorage,accountScope,generated);
   if(active){setOfflineMigrationPending(result.needsMigration);setOfflineKeyScope(accountScope);setOfflineKey(result.key);setOfflineKeySetup('ready')}
  })().catch(error=>{
   if(active){setOfflineKeySetupError(error.message);setOfflineKeySetup('error')}
  });
  return()=>{active=false};
 },[user?.id,accountScope,offlineKey,offlineKeyScope,offlineKeyRetry]);
 const rememberOfflineScope=profile=>{
  const userId=profile?.id,organizationId=profile?.organization?.id;
  if(!Number.isInteger(userId)||!Number.isInteger(organizationId))throw new Error('The authenticated profile is missing account identifiers');
  localStorage.setItem('cmrg:last-offline-scope',JSON.stringify({userId,organizationId}));
 };
 const unlockOfflineData=async event=>{
  event.preventDefault();setOfflineUnlockError('');setOfflineUnlocking(true);
  try{
   const configured=hasOfflineEncryption(localStorage,accountScope);
   if(!configured&&offlinePassphrase!==offlinePassphraseConfirm)throw new Error('The offline passphrases do not match');
   const result=await unlockOfflineEncryption(localStorage,accountScope,offlinePassphrase);
   pendingOfflinePassphrase.current=offlinePassphrase;
   setOfflineMigrationPending(result.needsMigration);setOfflineKeyScope(accountScope);setOfflineKey(result.key);
   setOfflinePassphrase('');setOfflinePassphraseConfirm('');
   setOfflineKeySetup('ready');
  }catch(error){setOfflineUnlockError(error.message)}
  finally{setOfflineUnlocking(false)}
 };
 const lockOfflineData=()=>{
  pendingOfflinePassphrase.current=null;
  setOfflineKey(null);setOfflineKeyScope(null);setOfflineMigrationPending(false);
  setOfflinePassphrase('');setOfflinePassphraseConfirm('');setOfflineUnlockError('');
  setDataScopeReady(null);setDrafts([]);setFinals([]);setForms([]);setSelected(null);setAnswers({});
 };
 useEffect(()=>{if(offlineKeyScope&&offlineKeyScope!==accountScope)lockOfflineData()},[offlineKeyScope,accountScope]);
 useEffect(()=>{
  if(!user||!offlineKey||offlineKeyScope!==accountScope)return;
  let active=true;
  setDataScopeReady(null);setScopeLoadError('');setDrafts([]);setFinals([]);setForms([]);setSelected(null);setAnswers({});
  (async()=>{
   try{
    const records=await readOfflineRecords(localStorage,accountScope,offlineKey,offlineMigrationPending);
    const cachedForms=await readCachedForms(localStorage,accountScope,offlineKey,offlineMigrationPending);
    await migrateQueuedMedia(accountScope,offlineKey,offlineMigrationPending);
    const savePendingPassphrase=async()=>{
     if(!pendingOfflinePassphrase.current)return;
     try{await offlinePassphraseVault.save(accountScope,pendingOfflinePassphrase.current)}
     catch(error){setNotice(`Offline data opened, but its key could not be saved in protected browser storage: ${error.message}`)}
     finally{pendingOfflinePassphrase.current=null}
    };
    if(offlineOnly){
     const profile=await readOfflineJson(localStorage,`cmrg:profile:${encodeURIComponent(accountScope)}`,offlineKey,null,false);
     if(!profile||profile.id!==user.id||profile.organization?.id!==user.organization?.id)throw new Error('No encrypted profile matches this offline account');
     if(user._offlineStub){await savePendingPassphrase();setUser(profile);return}
    }else{
     await writeOfflineJson(localStorage,`cmrg:profile:${encodeURIComponent(accountScope)}`,user,offlineKey);
     rememberOfflineScope(user);
    }
    await savePendingPassphrase();
    if(offlineMigrationPending)completeOfflineMigration(localStorage,accountScope);
    if(!active)return;
    setDrafts(records.drafts);setFinals(records.finals);setForms(cachedForms);setDataScopeReady(accountScope);
    setOfflineMigrationPending(false);
    if(hasUnscopedLegacyData(localStorage)||await hasUnownedLegacyMedia())setNotice('Unowned legacy offline data or media is still unencrypted, remains locked, and was not assigned to this account. Do not clear browser data; ask an administrator to decide how to recover or securely remove it.');
   }catch(error){
    if(!active)return;
    pendingOfflinePassphrase.current=null;
    setScopeLoadError(error.message);setError(error.message);setDataScopeReady(accountScope);
   }
  })();
  return()=>{active=false};
 },[accountScope,offlineKey,offlineKeyScope,offlineMigrationPending,offlineOnly,user]);
 useEffect(()=>{if(user&&offlineKey&&offlineKeyScope===accountScope){refresh();setBrandName(user.organization?.name||'');setBrandColor(user.organization?.brand?.primary||'#F04E45');setBrandLogo(user.organization?.brand?.logo||'');const timer=setInterval(refresh,30000);return()=>clearInterval(timer)}},[user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{
  if(!user||!offlineKey||offlineKeyScope!==accountScope||offlineOnly||user.role!=='enumerator'||user.tracking_enabled===false){setGps(null);setGpsError('');return}
  if(!navigator.geolocation){setGpsError('This device does not support location sharing');return}
  const id=navigator.geolocation.watchPosition(
   position=>{setGps({lat:position.coords.latitude,lon:position.coords.longitude,accuracy:position.coords.accuracy,capturedAt:new Date(position.timestamp).toISOString()});setGpsError('')},
   error=>{setGps(null);setGpsError(error.code===1?'Allow location access in browser settings to share your position':'Waiting for a GPS signal')},
   {enableHighAccuracy:true,maximumAge:10000},
  );
  return()=>navigator.geolocation.clearWatch(id)
 },[user?.id,user?.role,user?.tracking_enabled,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{
  if(!user||user.role!=='enumerator'||!navigator.getBattery){setBatteryLevel(null);return}
  let battery;
  const update=()=>setBatteryLevel(Math.round(battery.level*100));
  navigator.getBattery().then(value=>{battery=value;update();battery.addEventListener('levelchange',update)}).catch(()=>setBatteryLevel(null));
  return()=>{if(battery)battery.removeEventListener('levelchange',update)}
 },[user?.id,user?.role]);
 useEffect(()=>{if(selected){const computed=calculateFields(selected.schema?.fields||[],answers,{},selected.schema?.groups||[]);if(JSON.stringify(computed)!==JSON.stringify(answers))setAnswers(computed);}},[answers,selected]);
 const currentActiveSeconds=()=>getActiveDurationSeconds(activeDurationRef.current,activeSinceRef.current,Date.now(),document.visibilityState==='visible');
 useEffect(()=>{
  if(!selected||tab!=='interview'||!interviewStartedAt)return;
  const start=()=>{if(document.visibilityState==='visible'&&activeSinceRef.current===null)activeSinceRef.current=Date.now()};
  const pause=()=>{if(activeSinceRef.current!==null){activeDurationRef.current+=Math.max(0,Date.now()-activeSinceRef.current);activeSinceRef.current=null;setActiveDuration(getActiveDurationSeconds(activeDurationRef.current,null,Date.now(),false))}};
  const visibilityChanged=()=>document.visibilityState==='visible'?start():pause();
  const checkpoint=()=>{if(activeSinceRef.current!==null){const now=Date.now();activeDurationRef.current+=Math.max(0,now-activeSinceRef.current);activeSinceRef.current=now;setActiveDuration(getActiveDurationSeconds(activeDurationRef.current,null,now,false))}};
  start();
  document.addEventListener('visibilitychange',visibilityChanged);
  const timer=setInterval(checkpoint,10000);
  return()=>{clearInterval(timer);document.removeEventListener('visibilitychange',visibilityChanged);pause()};
 },[selected,tab,interviewStartedAt]);
 useEffect(()=>{
  if(!selected||tab!=='interview'||!interviewStartedAt||dataScopeReady!==accountScope||!offlineKey||offlineKeyScope!==accountScope)return;
  const timer=setTimeout(()=>{
   (async()=>{
    try{
     if(scopeLoadError)throw new Error(scopeLoadError);
     const draft={formId:selected.id,formVersionId:selected.version_id,assignmentId:selected.assignment_id,formSchema:selected.schema,title:selected.title,answers,startedAt:interviewStartedAt,activeDurationSeconds:currentActiveSeconds(),updatedAt:new Date().toISOString(),correctionOf:selected.correctionOf};
     const current=await readOfflineRecords(localStorage,accountScope,offlineKey,false);
     await persist([...current.drafts.filter(x=>x.formId!==selected.id||x.formVersionId!==selected.version_id),draft],current.finals);
    }catch(e){setError(`Could not autosave this encrypted interview: ${e.message}`)}
   })();
  },300);
  return()=>clearTimeout(timer);
 },[selected,answers,interviewStartedAt,activeDuration,tab,dataScopeReady,accountScope,scopeLoadError,offlineKey,offlineKeyScope]);
 useEffect(()=>{if(!offlineKey||offlineKeyScope!==accountScope||offlineOnly)return;if(tab==='projects'&&user){api('/api/projects?offset=0&limit=50').then(x=>setProjects(x.items||[])).catch(e=>setError(e.message));api('/api/assignments').then(setAssignments).catch(()=>{});if(['org_admin','super_admin','platform_admin'].includes(user.role))api('/api/admin/users').then(setAdminUsers).catch(()=>{});}if(tab==='admin'&&user&&['org_admin','research_manager','researcher','super_admin','platform_admin'].includes(user.role)){api('/api/projects?offset=0&limit=100').then(x=>setProjects(x.items||[])).catch(e=>setError(e.message));if(['org_admin','super_admin','platform_admin'].includes(user.role)){api('/api/admin/users').then(setAdminUsers).catch(()=>{});api('/api/integrations/odk/health').then(setOdkStatus).catch(()=>setOdkStatus({configured:false,connected:false}));api('/api/admin/security/country-access').then(setCountryAccess).catch(e=>setError(`Could not load country access settings: ${e.message}`));}}if(tab==='watch'&&user)api('/api/virtual-watch').then(setWatchData).catch(e=>setError(e.message));},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab!=='admin'||!canConfigureQuestionnaireAi||!user||!offlineKey||offlineKeyScope!==accountScope||offlineOnly)return;let active=true;setLoadingQuestionnaireAiProvider(true);setQuestionnaireAiApiKey('');setQuestionnaireAiProvider({provider:'local',model:'',base_url:'',has_api_key:false,masked_api_key:'',key_source:'',custom_endpoint_editable:false});api('/api/questionnaires/ai-provider').then(result=>{if(active)setQuestionnaireAiProvider(result)}).catch(e=>{if(active)setError(`Could not load AI provider settings: ${e.message}`)}).finally(()=>{if(active)setLoadingQuestionnaireAiProvider(false)});return()=>{active=false}},[tab,user?.id,user?.organization?.id,canConfigureQuestionnaireAi,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab!=='admin'||!user||!['org_admin','super_admin','platform_admin'].includes(user.role)||!offlineKey||offlineKeyScope!==accountScope||offlineOnly)return;api('/api/admin/security/totp').then(result=>setTotpEnabled(result.enabled)).catch(e=>setError(e.message));api('/api/admin/audit-logs?limit=50').then(setAdminAuditRows).catch(e=>setError(e.message))},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab!=='projects'||!selectedProjectId||!user||!offlineKey||offlineKeyScope!==accountScope||offlineOnly||!['org_admin','research_manager','super_admin','platform_admin'].includes(user.role))return;api(`/api/projects/${selectedProjectId}/team-directory`).then(setProjectTeamDirectory).catch(e=>{setProjectTeamDirectory([]);setError(e.message)})},[tab,selectedProjectId,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab!=='watch'||!user||!offlineKey||offlineKeyScope!==accountScope||offlineOnly)return;const timer=setInterval(()=>api('/api/virtual-watch').then(setWatchData).catch(()=>{}),30000);return()=>clearInterval(timer)},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab==='review'&&user&&offlineKey&&offlineKeyScope===accountScope&&!offlineOnly)loadSubmissions(true)},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab==='report'&&user&&offlineKey&&offlineKeyScope===accountScope&&!offlineOnly)api('/api/assignments').then(setAssignments).catch(e=>setError(`Could not load active assignments: ${e.message}`))},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(tab==='forms'&&user?.role==='enumerator'&&offlineKey&&offlineKeyScope===accountScope&&!offlineOnly)api('/api/assignments').then(setAssignments).catch(e=>setError(`Could not load assignment instructions: ${e.message}`))},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(((tab==='forms'&&['supervisor','research_manager','org_admin','super_admin','platform_admin'].includes(user?.role))||(tab==='admin'&&user?.role==='researcher'))&&user&&offlineKey&&offlineKeyScope===accountScope&&!offlineOnly)api('/api/questionnaire-drafts').then(setQuestionnaireDrafts).catch(e=>setError(`Could not load questionnaire drafts: ${e.message}`))},[tab,user,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 useEffect(()=>{if(user&&dataScopeReady===accountScope&&navigator.onLine&&finals.length&&!offlineOnly&&offlineKey&&offlineKeyScope===accountScope)syncAll();},[user,dataScopeReady,accountScope,offlineOnly,offlineKey,offlineKeyScope,finals]);
 useEffect(()=>{if(!user||!offlineKey||offlineKeyScope!==accountScope||offlineOnly||!['supervisor','research_manager','situation_room_officer','org_admin','super_admin','platform_admin'].includes(user.role))return;const protocols=token()?['cmrg-auth',token()]:[];const ws=new WebSocket(WS_API+`/api/live/${user.organization.id}`,protocols);ws.onmessage=e=>{const v=JSON.parse(e.data);if(v.type==='location')setLocations(old=>[v,...old.filter(x=>x.user_id!==v.user_id)]);if(v.type==='submission'){setSituationRefreshKey(key=>key+1);const flags=v.quality_flags?.length?` (${v.quality_flags.join(', ')})`:'';setNotice(`${v.verified?'Verified interview':'Review required'} — ${v.enumerator}: ${v.form}${flags}`)}if(v.type==='submissions_imported'){setSituationRefreshKey(key=>key+1);setNotice(`${v.count} imported submission(s) are available in the Situation Room.`)}if(v.type==='field_incident'||v.type==='field_incident_updated'){setSituationRefreshKey(key=>key+1);setNotice(`Field report ${v.type==='field_incident'?'received':'updated'}: ${v.reporter_name} · ${v.category.replaceAll('_',' ')}`)}if(v.type==='messenger_message'||v.type==='messenger_read')setSituationRefreshKey(key=>key+1);if(v.type==='verification')setNotice(`Field verification rejected — ${v.enumerator}: ${v.form} (${v.reason})`)};return()=>ws.close()},[user,authRevision,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 const authenticate=async payload=>{setError('');setAuthMessage('');try{const data=await api('/api/auth/login',{method:'POST',body:JSON.stringify(payload)});if(data.mfa_required){setMfaChallenge(data.challenge);setMfaCode('');setAuthMessage('Enter the current code from your authenticator app or one unused recovery code.');return}localStorage.removeItem('field_token');sessionStorage.removeItem('field_token');localStorage.removeItem('cmrg_signed_out');setPassword('');setOfflineOnly(false);setUser(data.user)}catch(e){setError(e.message)}};
 const verifyAdminMfa=async()=>{setError('');try{const data=await api('/api/auth/mfa/verify',{method:'POST',body:JSON.stringify({challenge:mfaChallenge,code:mfaCode})});setMfaChallenge('');setMfaCode('');localStorage.removeItem('field_token');sessionStorage.removeItem('field_token');localStorage.removeItem('cmrg_signed_out');setPassword('');setOfflineOnly(false);setUser(data.user)}catch(e){setError(e.message)}};
 const bootstrapOwner=async payload=>{setError('');setAuthMessage('');try{const data=await api('/api/auth/register',{method:'POST',body:JSON.stringify(payload)});if(!data.user){setAuthMessage(data.message||'Your request is waiting for administrator approval.');setMode('login');return}localStorage.removeItem('field_token');sessionStorage.removeItem('field_token');localStorage.removeItem('cmrg_signed_out');setOfflineOnly(false);setUser(data.user)}catch(e){setError(e.message)}};
 const requestAccess=async payload=>{setError('');setAuthMessage('');try{const result=await api('/api/auth/access-requests',{method:'POST',body:JSON.stringify(payload)});setAuthMessage(result.message);setMode('login')}catch(e){setError(e.message)}};
 const requestAccessFromLegacyForm=payload=>{const departmentByRole={'Enumerator':'Field Operations','Field Supervisor':'Field Operations','Research Manager':'Research and Project Management','Researcher / Survey Author':'Research and Project Management','Data Analyst':'Data Processing and Analytics','Situation Room Officer':'Situation Room','Administrator':'Administration'};return requestAccess({...payload,confirm_email:payload.email,department:departmentByRole[payload.requested_role]||'Field Operations',reason:'',confirm_password:payload.password})};
 const requestPasswordReset=async resetEmail=>{setError('');setAuthMessage('');try{const result=await api('/api/auth/password/forgot',{method:'POST',body:JSON.stringify({email:resetEmail})});setAuthMessage(result.message)}catch(e){setError(e.message)}};
 const resetPassword=async payload=>{setError('');setAuthMessage('');try{const result=await api('/api/auth/password/reset',{method:'POST',body:JSON.stringify(payload)});setAuthMessage(result.message);setPassword('');setRecoveryToken('');setMode('login')}catch(e){setError(e.message)}};
 const resendVerification=async payload=>{setError('');setAuthMessage('');try{const result=await api('/api/auth/access-requests/resend-verification',{method:'POST',body:JSON.stringify(payload)});setAuthMessage(result.message);setMode('login')}catch(e){setError(e.message)}};
 const submitRequestedInformation=async payload=>{setError('');setAuthMessage('');try{const result=await api('/api/auth/access-requests/information',{method:'POST',body:JSON.stringify(payload)});setAuthMessage(result.message);setMode('login')}catch(e){setError(e.message)}};
 const requestOtp=async()=>{try{await api('/api/auth/phone/request-otp',{method:'POST',body:JSON.stringify({phone})});setOtpSent(true);setPhoneVerified(false);setNotice('Verification code sent to your phone')}catch(e){setError(e.message)}};
 const verifyOtp=async()=>{try{await api('/api/auth/phone/verify-otp',{method:'POST',body:JSON.stringify({phone,code:otpCode})});setPhoneVerified(true);setNotice('Phone number verified')}catch(e){setError(e.message)}};
 const logout=async()=>{if(selected&&tab==='interview'&&!await saveDraft())return;localStorage.setItem('cmrg_signed_out','1');const revoke=navigator.onLine?api('/api/auth/logout',{method:'POST'}).catch(()=>{setAuthMessage('Signed out on this device. Server session revocation could not be confirmed; reconnect before using the app again.') }):Promise.resolve();localStorage.removeItem('field_token');sessionStorage.removeItem('field_token');lockOfflineData();setOfflineOnly(false);setUser(null);setForms([]);setDrafts([]);setFinals([]);setDataScopeReady(null);setScopeLoadError('');setSelected(null);setAnswers({});setLocations([]);setTab('home');return revoke};
 const logoutHandler=useRef(logout);logoutHandler.current=logout;
 useEffect(()=>{
  if(!user||!['org_admin','platform_admin','super_admin'].includes(user.role))return;
  lastUserActivityAt=Date.now();
  let expired=false;
  const checkIdle=()=>{const idleFor=Date.now()-lastUserActivityAt;if(idleFor>=15*60*1000&&!expired){expired=true;logoutHandler.current?.();return}setAdminIdleWarning(idleFor>=14*60*1000)};
  const checkTimer=setInterval(checkIdle,1000);
  const heartbeat=setInterval(()=>{if(Date.now()-lastUserActivityAt<60*1000)api('/api/me').catch(()=>{})},30000);
  return()=>{clearInterval(checkTimer);clearInterval(heartbeat);setAdminIdleWarning(false)};
 },[user?.id,user?.role]);
 const createProject=async()=>{try{const p=await api('/api/projects',{method:'POST',body:JSON.stringify({name:projectName,description:projectDescription,client_name:projectClientName,client_organization:projectClientOrganization,client_contact:projectClientContact,objectives:projectObjectives,start_date:projectStartDate||null,end_date:projectEndDate||null})});setProjects(old=>[p,...old]);setProjectName('');setProjectDescription('');setProjectClientName('');setProjectClientOrganization('');setProjectClientContact('');setProjectObjectives('');setProjectStartDate('');setProjectEndDate('');setNotice('Research project created')}catch(e){setError(e.message)}};
 const validateQuestionnaireSchema=async schema=>{const report=await api('/api/forms/validate',{method:'POST',body:JSON.stringify({schema})});if(!report.valid)throw new Error(report.errors.map(issue=>`${issue.path}: ${issue.message}`).join('\n'));return report.warnings||[]};
 const validationNotice=(message,warnings)=>warnings.length?`${message} Review validation warnings: ${warnings.map(issue=>issue.message).join(' ')}`:message;
 const createFormFromBuilder=async()=>{try{const schema=buildBuilderSchema();const warnings=await validateQuestionnaireSchema(schema);const data=editingQuestionnaireDraftId?await api(`/api/questionnaire-drafts/${editingQuestionnaireDraftId}`,{method:'PUT',body:JSON.stringify({title,schema,project_id:selectedProjectId?Number(selectedProjectId):null})}):await api('/api/forms',{method:'POST',body:JSON.stringify({title,project_id:selectedProjectId?Number(selectedProjectId):null,schema})});setQuestionnaireDrafts(old=>[data,...old.filter(draft=>draft.id!==data.id)]);setEditingQuestionnaireDraftId(null);setNotice(validationNotice('Questionnaire saved as a draft. Submit it for independent review before publication.',warnings))}catch(e){setError(e.message)}};
 const buildBuilderSchema=()=>{const nodes=toQuestionnaireSchema(builderFields,builderSections,slugify);return {schema_version:1,...nodes,...(builderDefaultLanguage.trim()?{default_language:builderDefaultLanguage.trim()}:{}),builder_version:1}};
 useEffect(()=>{if(tab!=='admin')return;try{setSchemaText(JSON.stringify(buildBuilderSchema(),null,2))}catch(error){setError(`Visual questionnaire has an invalid structure: ${error.message}`)}},[builderFields,builderSections,builderDefaultLanguage,tab]);
 const previewBuilder=()=>{try{const schema=buildBuilderSchema();setPreviewSchema(schema);setPreviewAnswers(initialAnswers(schema));setInterviewLanguage(schema.default_language||null);setTab('preview');setError('')}catch(e){setError(e.message)}};
 const moveBuilderQuestion=(fromIndex,toIndex)=>setBuilderFields(old=>moveQuestion(old,fromIndex,toIndex));
 const addBuilderQuestion=()=>setBuilderFields(old=>[...old,{_builderId:`builder-question-${builderQuestionSequence.current++}`,sectionId:'',label:'',hint:'',label_translations:{},hint_translations:{},type:'text',required:true,choices:[]}]);
 const updateBuilderQuestion=(id,patch)=>setBuilderFields(old=>old.map(field=>field._builderId===id?{...field,...patch}:field));
 const addBuilderSection=()=>{const label=builderSectionLabel.trim();if(!label){setError('Enter a section title.');return}const id=`builder-section-${builderSectionSequence.current++}`;setBuilderSections(old=>[...old,{id,label,type:'group',parentId:''}]);setBuilderSectionLabel('');setError('')};
 const removeBuilderSection=id=>{setBuilderSections(old=>old.filter(section=>section.id!==id).map(section=>section.parentId===id?{...section,parentId:''}:section));setBuilderFields(old=>old.map(field=>field.sectionId===id?{...field,sectionId:''}:field))};
 const createForm=async()=>{try{const schema=JSON.parse(schemaText);const warnings=await validateQuestionnaireSchema(schema);const data=await api('/api/forms',{method:'POST',body:JSON.stringify({title,project_id:selectedProjectId?Number(selectedProjectId):null,schema})});setQuestionnaireDrafts(old=>[data,...old.filter(draft=>draft.id!==data.id)]);setNotice(validationNotice('Questionnaire saved as a draft. Submit it for independent review before publication.',warnings))}catch(e){setError(e.message)}};
 const generateQuestionnaire=async()=>{if(questionnaireBrief.trim().length<10){setError('Describe the research audience, topics, and any GPS or media requirements in at least 10 characters.');return}setGeneratingQuestionnaire(true);setError('');try{const generated=await api('/api/questionnaires/ai-generate',{method:'POST',body:JSON.stringify({brief:questionnaireBrief.trim()})});const editor=fromQuestionnaireSchema(generated.schema,`generated-${Date.now()}`);setTitle(generated.title);setBuilderFields(editor.fields);setBuilderSections(editor.sections);setBuilderDefaultLanguage(generated.schema.default_language||'');setSchemaText(JSON.stringify(generated.schema,null,2));setEditingQuestionnaireDraftId(null);const providerLabels={local:'built-in smart generator',gemini:'Google AI Studio (Gemini)',groq:'Groq',openai:'OpenAI',custom:'custom OpenAI-compatible provider'};setNotice(`Generated with ${providerLabels[generated.provider]||generated.provider}. Review and edit the draft below before saving it.`);setError('')}catch(e){setError(e.message)}finally{setGeneratingQuestionnaire(false)}};
 const saveQuestionnaireAiProvider=async(clearApiKey=false)=>{setSavingQuestionnaireAiProvider(true);setError('');try{const payload={provider:questionnaireAiProvider.provider,model:questionnaireAiProvider.model,base_url:questionnaireAiProvider.base_url,clear_api_key:clearApiKey};if(!clearApiKey&&questionnaireAiApiKey.trim())payload.api_key=questionnaireAiApiKey.trim();const saved=await api('/api/questionnaires/ai-provider',{method:'PUT',body:JSON.stringify(payload)});setQuestionnaireAiProvider(saved);setQuestionnaireAiApiKey('');setNotice('AI provider settings saved securely. API keys are encrypted in the server data vault and are not returned to this device.')}catch(e){setError(e.message)}finally{setSavingQuestionnaireAiProvider(false)}};
 const testQuestionnaireAiProvider=async()=>{setTestingQuestionnaireAiProvider(true);setError('');try{const result=await api('/api/questionnaires/ai-provider/test',{method:'POST'});const label=questionnaireAiProviders.find(([value])=>value===result.provider)?.[1]||result.provider;setNotice(`${label} connection succeeded${result.model?` using ${result.model}`:''}.`)}catch(e){setError(e.message)}finally{setTestingQuestionnaireAiProvider(false)}};
 const openFormVersions=async form=>{setEditingFormId(form.id);setTitle(form.title);setSchemaText(JSON.stringify(form.schema,null,2));try{setFormVersions(await api(`/api/forms/${form.id}/versions`))}catch(e){setFormVersions([]);setError(e.message)}};
 const publishFormVersion=async()=>{if(!editingFormId)return;try{const schema=JSON.parse(schemaText);const warnings=await validateQuestionnaireSchema(schema);const data=await api(`/api/forms/${editingFormId}/versions`,{method:'POST',body:JSON.stringify({title,schema})});setQuestionnaireDrafts(old=>[data,...old.filter(draft=>draft.id!==data.id)]);setNotice(validationNotice('Questionnaire revision saved as a draft. Submit it for independent review before publication.',warnings));setEditingFormId(null);try{setFormVersions(await api(`/api/forms/${editingFormId}/versions`))}catch(e){setError(`Draft created, but version history could not be refreshed: ${e.message}`)}}catch(e){setError(e.message)}};
 const importFile=async e=>{const file=e.target.files?.[0];if(!file)return;const body=new FormData();body.append('file',file);if(selectedProjectId)body.append('project_id',selectedProjectId);try{const data=await api('/api/forms/import',{method:'POST',body});setQuestionnaireDrafts(old=>[data,...old.filter(draft=>draft.id!==data.id)]);setNotice('XLSForm imported as a draft. Review and submit it for Situation Room approval.')}catch(x){setError(x.message)}e.target.value=''};
 const openQuestionnaireDraft=draft=>{try{const editor=fromQuestionnaireSchema(draft.schema,`draft-${draft.id}`);setEditingQuestionnaireDraftId(draft.id);setTitle(draft.title);setBuilderFields(editor.fields);setBuilderSections(editor.sections);setBuilderDefaultLanguage(draft.schema.default_language||'');setSchemaText(JSON.stringify(draft.schema,null,2));setSelectedProjectId(draft.project_id?String(draft.project_id):'');setTab('admin');setError('')}catch(e){setError(`Could not load this draft into the visual editor: ${e.message}`)}};
 const saveQuestionnaireDraft=async()=>{if(!editingQuestionnaireDraftId)return;try{const schema=buildBuilderSchema();const warnings=await validateQuestionnaireSchema(schema);const data=await api(`/api/questionnaire-drafts/${editingQuestionnaireDraftId}`,{method:'PUT',body:JSON.stringify({title,schema,project_id:selectedProjectId?Number(selectedProjectId):null})});setQuestionnaireDrafts(old=>[data,...old.filter(draft=>draft.id!==data.id)]);setNotice(validationNotice('Draft changes saved.',warnings));setEditingQuestionnaireDraftId(null)}catch(e){setError(e.message)}};
 const submitQuestionnaireDraft=async draft=>{try{const data=await api(`/api/questionnaire-drafts/${draft.id}/submit`,{method:'POST'});setQuestionnaireDrafts(old=>old.map(item=>item.id===data.id?data:item));setNotice('Questionnaire submitted for independent review.')}catch(e){setError(e.message)}};
 const reviewQuestionnaireDraft=async(draft,action)=>{try{const body=action==='request-changes'?{method:'POST',body:JSON.stringify({note:questionnaireReviewNote})}:{method:'POST'};const data=await api(`/api/questionnaire-drafts/${draft.id}/${action}`,body);setQuestionnaireDrafts(old=>old.map(item=>item.id===data.id?data:item));setQuestionnaireReviewNote('');setNotice(action==='approve'?'Questionnaire approved; it is not published until a manager publishes it.':'Questionnaire returned to its author with review notes.')}catch(e){setError(e.message)}};
 const publishQuestionnaireDraft=async draft=>{try{const result=await api(`/api/questionnaire-drafts/${draft.id}/publish`,{method:'POST'});setQuestionnaireDrafts(old=>old.map(item=>item.id===result.draft.id?result.draft:item));setForms(old=>[result.form,...old.filter(form=>form.id!==result.form.id)]);setNotice(`Published ${result.form.title} as version ${result.form.version_number}. Existing assignments remain pinned to their versions.`)}catch(e){setError(e.message)}};
 const begin=f=>{activeDurationRef.current=0;activeSinceRef.current=null;setActiveDuration(0);setSelected(f);setAnswers(initialAnswers(f.schema));setInterviewStartedAt(Date.now());setTab('interview')};
 const resumeDraft=d=>{const f=forms.find(x=>x.id===d.formId&&(d.formVersionId==null||x.version_id===d.formVersionId)&&(d.assignmentId==null||x.assignment_id===d.assignmentId));const schema=d.formSchema||f?.schema;if(!schema){setError('The questionnaire version for this draft is unavailable on this device. Download it again before resuming.');return;}const savedDuration=Number(d.activeDurationSeconds);activeDurationRef.current=(Number.isFinite(savedDuration)?Math.max(0,savedDuration):0)*1000;activeSinceRef.current=null;setActiveDuration(Math.floor(activeDurationRef.current/1000));setSelected({...f,id:d.formId,title:d.title||f?.title,schema,version_id:d.formVersionId??f?.version_id,assignment_id:d.assignmentId??f?.assignment_id,correctionOf:d.correctionOf});setAnswers(d.answers||{});setInterviewStartedAt(d.startedAt||Date.now());setTab('interview')};
 const saveDraft=async()=>{if(!selected)return false;const draft={formId:selected.id,formVersionId:selected.version_id,assignmentId:selected.assignment_id,formSchema:selected.schema,title:selected.title,answers,startedAt:interviewStartedAt||Date.now(),activeDurationSeconds:currentActiveSeconds(),updatedAt:new Date().toISOString(),correctionOf:selected.correctionOf};if(await persist([...drafts.filter(x=>x.formId!==selected.id||x.formVersionId!==selected.version_id||x.assignmentId!==selected.assignment_id),draft],finals)){setNotice('Draft saved with account-scoped encryption on this browser.');return true}return false};
 const finalize=async()=>{
  if(!selected)return;
  const validation=validateTree(selected.schema,answers);
  if(validation.length){setError(validation.slice(0,5).join(' · '));return}
  const calculated=calculateFields(selected.schema?.fields||[],answers,{},selected.schema?.groups||[]);
  const record={formId:selected.id,formVersionId:selected.version_id,assignmentId:selected.assignment_id,formSchema:selected.schema,title:selected.title,answers:calculated,instance_id:crypto.randomUUID(),correctionOf:selected.correctionOf,lat:gps?.lat,lon:gps?.lon,accuracy:gps?.accuracy,gpsCapturedAt:gps?.capturedAt,durationSeconds:currentActiveSeconds(),createdAt:new Date().toISOString(),syncStatus:'queued'};
  const remainingDrafts=drafts.filter(item=>item.formId!==selected.id||item.formVersionId!==selected.version_id||item.assignmentId!==selected.assignment_id);
  const next=[...finals,record];
  if(!await persist(remainingDrafts,next))return;
  try{
   await syncOne(record);
   if(await persist(remainingDrafts,next.filter(item=>item.instance_id!==record.instance_id)))setNotice('Interview submitted');
   else setNotice('The server accepted the interview, but this device could not remove its local queue entry. Sync again to safely reconcile it.');
  }catch(err){
   const failedRecord={...record,submissionAccepted:Boolean(err.submissionAccepted),syncStatus:needsManualCorrection(err)?'needs_attention':'queued',syncError:err.message,lastSyncAttemptAt:new Date().toISOString()};
   const failedQueue=next.map(item=>item.instance_id===record.instance_id?failedRecord:item);
   await persist(remainingDrafts,failedQueue);
   setNotice(err.submissionAccepted?'The server accepted the interview, but local media cleanup failed. The queued retry is safe.':needsManualCorrection(err)?`Server rejected the interview (HTTP ${err.status}): ${err.message}. It remains saved and will not be retried automatically; review it in Upload queue.`:'The server could not be reached. The interview remains queued for sync.');
  }
  setSelected(null);setInterviewStartedAt(null);setTab('home');
 };
 const syncOne=async r=>{
  const owner=accountScope,allPending=await getQueuedMedia(owner,offlineKey),referenced=getOfflineMediaIds(r.answers);
  const pending=allPending.filter(item=>referenced.has(item.id));
  const assets=await uploadQueuedMedia(pending,{
   upload:async item=>{const body=new FormData();body.append('file',item.blob,item.name);body.append('upload_key',item.id);return api('/api/media',{method:'POST',body})},
   saveUploaded:(id,asset)=>markQueuedMediaUploaded(id,asset,owner,offlineKey),
   wait:milliseconds=>new Promise(resolve=>setTimeout(resolve,milliseconds)),
  });
  const idMap=Object.fromEntries(Object.entries(assets).map(([id,asset])=>[id,{media_id:asset.id,name:asset.name,content_type:asset.content_type,size_bytes:asset.size_bytes}]));
  const replace=value=>{if(Array.isArray(value))return value.map(replace);if(value&&typeof value==='object'){if(value.offline_media_id&&idMap[value.offline_media_id])return idMap[value.offline_media_id];return Object.fromEntries(Object.entries(value).map(([key,item])=>[key,replace(item)]))}return value};
  const result=await api('/api/submissions',{method:'POST',body:JSON.stringify({form_id:r.formId,form_version_id:r.formVersionId,assignment_id:r.assignmentId,instance_id:r.instance_id,answers:replace(r.answers),latitude:r.lat,longitude:r.lon,gps_accuracy:r.accuracy,gps_captured_at:r.gpsCapturedAt,duration_seconds:r.durationSeconds??0})});
  try{await cleanupInterviewMedia(r.answers,{getQueuedMedia:()=>getQueuedMedia(owner,offlineKey),removeQueuedMedia:id=>removeQueuedMedia(id,owner)})}catch(error){error.submissionAccepted=true;throw error}
  return result;
 };
 const syncAll=async()=>{
  if(!offlineKey||offlineKeyScope!==accountScope||dataScopeReady!==accountScope||syncLock.current)return;
  syncLock.current=true;
  let remaining=[...finals],failure='';
  try{
   for(const record of finals){
    if(record.syncStatus==='needs_attention')continue;
    try{
     if(record.submissionAccepted){
      await cleanupInterviewMedia(record.answers,{getQueuedMedia:()=>getQueuedMedia(accountScope,offlineKey),removeQueuedMedia:id=>removeQueuedMedia(id,accountScope)});
     }else await syncOne(record);
     remaining=remaining.filter(item=>item.instance_id!==record.instance_id);
     if(!await persist(drafts,remaining)){
      failure='The server accepted an interview, but this device could not update its local queue. A retry is safe; the server uses an idempotency key.';
      break;
     }
    }catch(err){
     const failed={...record,submissionAccepted:Boolean(err.submissionAccepted||record.submissionAccepted),syncStatus:needsManualCorrection(err)?'needs_attention':'queued',syncError:err.message,lastSyncAttemptAt:new Date().toISOString()};
     remaining=remaining.map(item=>item.instance_id===record.instance_id?failed:item);
     if(!await persist(drafts,remaining))failure='Sync failed and this device could not save the latest queue status. The interview data remains in its previous local state.';
     else if(err.submissionAccepted)failure='The server accepted an interview, but local media cleanup failed. Its queued retry will finish cleanup without resubmitting the interview.';
     else if(needsManualCorrection(err))failure=`Server rejected an interview (HTTP ${err.status}): ${err.message}. It remains saved and will not be retried automatically; review it in Upload queue.`;
     else failure='The server could not be reached. Some interviews remain queued.';
     break;
    }
   }
   const attentionCount=remaining.filter(item=>item.syncStatus==='needs_attention').length;
   setNotice(failure||(remaining.length?`${remaining.length} interview(s) remain queued${attentionCount?`; ${attentionCount} need correction in Upload queue`:''}.`:'Sync complete'));
  }finally{syncLock.current=false}
 };
 const openCorrectionDraft=async record=>{const existingCorrection=drafts.find(item=>item.formId===record.formId&&item.formVersionId===record.formVersionId&&item.assignmentId===record.assignmentId&&item.correctionOf===record.instance_id);if(existingCorrection){resumeDraft(existingCorrection);setNotice('Resumed the existing corrected copy. The rejected original remains preserved in Upload queue.');return}if(drafts.some(item=>item.formId===record.formId&&item.formVersionId===record.formVersionId&&item.assignmentId===record.assignmentId)){setError('Save or finish the existing draft for this questionnaire version before creating a correction copy. The rejected interview remains unchanged.');return}const matchingForm=forms.find(form=>form.id===record.formId&&form.version_id===record.formVersionId&&(record.assignmentId==null||form.assignment_id===record.assignmentId));const schema=record.formSchema||matchingForm?.schema;if(!schema){setError('The questionnaire version for this rejected interview is unavailable on this device. The original interview remains saved in Upload queue.');return}const startedAt=Date.now();const correctedAnswers=clearGpsAnswers(schema,record.answers);const draft={formId:record.formId,formVersionId:record.formVersionId,assignmentId:record.assignmentId,formSchema:schema,title:record.title,answers:correctedAnswers,startedAt,activeDurationSeconds:0,updatedAt:new Date().toISOString(),correctionOf:record.instance_id};if(!await persist([...drafts,draft],finals))return;activeDurationRef.current=0;activeSinceRef.current=null;setActiveDuration(0);setGps(null);setSelected({...matchingForm,id:record.formId,title:record.title,schema,version_id:record.formVersionId,assignment_id:record.assignmentId,correctionOf:record.instance_id});setAnswers(correctedAnswers);setInterviewStartedAt(startedAt);setTab('interview');setNotice('A corrected copy is open with a new interview ID. The rejected original remains preserved; GPS answers and the previous location fix were cleared and must be captured again.')};
 useEffect(()=>{const online=async()=>{if(offlineOnly){try{const profile=await api('/api/me');rememberOfflineScope(profile);setUser(profile);setOfflineOnly(false)}catch(error){if(error.status===401||error.status===403){localStorage.removeItem('field_token');sessionStorage.removeItem('field_token');lockOfflineData();setUser(null);setOfflineOnly(false);setShowAuth(true);setMode('login');setError('Sign in again to synchronize this account’s encrypted offline records.')}else setError(`Offline session could not be revalidated: ${error.message}`)}return}await syncAll()};window.addEventListener('online',online);return()=>window.removeEventListener('online',online)},[finals,offlineOnly,offlineKey,offlineKeyScope,accountScope,dataScopeReady]);
 const sendLocation=async()=>{if(gps&&offlineKey&&offlineKeyScope===accountScope&&!offlineOnly&&user?.role==='enumerator'&&user.tracking_enabled!==false){try{const result=await api('/api/location',{method:'POST',body:JSON.stringify({latitude:gps.lat,longitude:gps.lon,accuracy:gps.accuracy,battery:batteryLevel})});if(result.tracking_enabled===false){setGpsError(result.message);return}setGpsError('')}catch(e){setGpsError(`Location update delayed: ${e.message}`)}}};
 const saveBranding=async()=>{try{const data=await api('/api/admin/organization/branding',{method:'PATCH',body:JSON.stringify({name:brandName,primary_color:brandColor,logo_url:brandLogo})});setUser(old=>({...old,organization:{...old.organization,name:data.name,brand:{...old.organization.brand,name:data.name,primary:data.primary_color,logo:data.logo_url}}}));setNotice('Organisation branding updated')}catch(e){setError(e.message)}};
 const saveCountryAccess=async()=>{try{const updated=await api('/api/admin/security/country-access',{method:'PATCH',body:JSON.stringify({enabled:countryAccess.enabled,mode:countryAccess.mode,countries:countryAccess.countries})});setCountryAccess(updated);setNotice(updated.enabled?'Country access restrictions enabled and saved.':'Country access settings saved; restrictions remain disabled.')}catch(e){setError(e.message)}};
 const beginTotpSetup=async()=>{try{const result=await api('/api/admin/security/totp/setup',{method:'POST',body:JSON.stringify({current_password:totpCurrentPassword})});setTotpSetup(result);setTotpCode('');setTotpRecoveryCodes([]);setTotpCurrentPassword('')}catch(e){setError(e.message)}};
 const confirmTotpSetup=async()=>{try{const result=await api('/api/admin/security/totp/confirm',{method:'POST',body:JSON.stringify({code:totpCode})});setTotpEnabled(true);setTotpSetup(null);setTotpCode('');setTotpRecoveryCodes(result.recovery_codes);setNotice('Two-factor authentication enabled. Save these recovery codes somewhere secure; they are shown only once.')}catch(e){setError(e.message)}};
 const disableTotp=async()=>{try{await api('/api/admin/security/totp/disable',{method:'POST',body:JSON.stringify({current_password:totpCurrentPassword,code:totpCode})});setTotpEnabled(false);setTotpCode('');setTotpCurrentPassword('');setTotpRecoveryCodes([]);setNotice('Two-factor authentication disabled')}catch(e){setError(e.message)}};
 const refreshAdminAudit=async()=>{try{setAdminAuditRows(await api('/api/admin/audit-logs?limit=50'))}catch(e){setError(e.message)}};
 const saveCountryAccessException=async()=>{try{if(!countryExceptionUserId)throw new Error('Choose an active, verified account.');if(!countryExceptionExpiresAt)throw new Error('Choose an exception expiry.');const updated=await api(`/api/admin/security/country-access/users/${countryExceptionUserId}/exception`,{method:'PUT',body:JSON.stringify({expires_at:new Date(countryExceptionExpiresAt).toISOString(),reason:countryExceptionReason})});setCountryAccess(old=>({...old,exceptions:[updated,...(old.exceptions||[]).filter(item=>item.user_id!==updated.user_id)]}));setCountryExceptionUserId('');setCountryExceptionExpiresAt('');setCountryExceptionReason('');setNotice(`Temporary country access approved for ${updated.name} until ${new Date(updated.expires_at).toLocaleString()}.`)}catch(e){setError(e.message)}};
 const revokeCountryAccessException=async exception=>{try{await api(`/api/admin/security/country-access/users/${exception.user_id}/exception`,{method:'DELETE'});setCountryAccess(old=>({...old,exceptions:(old.exceptions||[]).filter(item=>item.user_id!==exception.user_id)}));setNotice(`Temporary country access revoked for ${exception.name}.`)}catch(e){setError(e.message)}};
 const createAssignment=async()=>{try{const a=await api(`/api/projects/${selectedProjectId}/assignments`,{method:'POST',body:JSON.stringify({form_id:Number(assignmentFormId),enumerator_id:Number(assignmentUserId),target_count:Number(assignmentTarget||0),due_at:assignmentDueAt?new Date(assignmentDueAt).toISOString():null})});setAssignments(old=>[a,...old.filter(x=>!(x.project_id===a.project_id&&x.form_id===a.form_id&&x.enumerator_id===a.enumerator_id))]);setNotice(a.notification_status==='failed'?'Assignment saved, but its email notification could not be delivered.':a.notification_status==='skipped_unverified'?'Assignment saved, but email was not sent because the enumerator address is unverified.':a.notification_status==='sent'?'Assignment saved and the enumerator was notified by email.':'Questionnaire assigned to enumerator. Existing assignments keep their pinned questionnaire version.')}catch(e){setError(e.message)}};
 const updateAssignmentState=updated=>{setAssignments(old=>old.map(item=>item.id===updated.id?{...item,...updated}:item));if(updated.notification_status==='failed')setNotice('Assignment updated, but its email notification could not be delivered.');else if(updated.notification_status==='sent')setNotice('Assignment updated and the enumerator was notified by email.')};
 const updateAssignment=async(id,payload)=>{try{const updated=await api(`/api/assignments/${id}`,{method:'PATCH',body:JSON.stringify(payload)});updateAssignmentState(updated)}catch(e){setError(e.message)}};
 const changePassword=async()=>{try{await api('/api/me/password',{method:'PATCH',body:JSON.stringify({current_password:currentPassword,new_password:newPassword})});setAuthRevision(value=>value+1);setCurrentPassword('');setNewPassword('');setNotice('Password changed successfully; other sessions have been signed out')}catch(e){setError(e.message)}};
 const updateAdminUser=async(u,patch)=>{try{await api(`/api/admin/users/${u.id}`,{method:'PATCH',body:JSON.stringify(patch)});setAdminUsers(old=>old.map(x=>x.id===u.id?{...x,...patch}:x));setNotice('User settings updated')}catch(e){setError(e.message)}};
 useEffect(()=>{if(!user||!offlineKey||offlineKeyScope!==accountScope||offlineOnly||user.role!=='enumerator'||user.tracking_enabled===false||!gps)return;sendLocation();const id=setInterval(sendLocation,15000);return()=>clearInterval(id)},[user,gps,batteryLevel,offlineKey,offlineKeyScope,accountScope,offlineOnly]);
 const fieldControl=(f,bag=answers,setBag=setAnswers,context={},language=null,schema=selected?.schema||{})=>{
  const value=bag[f.name]??'';
  const set=v=>setBag(a=>({...a,[f.name]:v}));
  if(f.type==='select')return <select value={value} onChange={e=>set(e.target.value)}><option value="">Choose…</option>{(f.choices||[]).filter(c=>!f.choice_filter||evaluateXls(f.choice_filter,{...bag,...c},context)).map(c=><option key={c.value} value={c.value}>{localizedText(c,'label',schema,language)}</option>)}</select>;
  if(f.type==='select_multiple')return <div className="choice-list">{(f.choices||[]).filter(c=>!f.choice_filter||evaluateXls(f.choice_filter,{...bag,...c},context)).map(c=><label key={c.value}><input type="checkbox" checked={(Array.isArray(value)?value:[]).includes(c.value)} onChange={e=>set(e.target.checked?[...(Array.isArray(value)?value:[]),c.value]:(Array.isArray(value)?value:[]).filter(x=>x!==c.value))}/>{localizedText(c,'label',schema,language)}</label>)}</div>;
  if(f.type==='number')return <input type="number" value={value} onChange={e=>set(e.target.value)} min={f.constraint?.match(/\.\s*>=?\s*(-?\d+(?:\.\d+)?)/)?.[1]} />;
  if(f.type==='date')return <input type="date" value={value} onChange={e=>set(e.target.value)}/>;
  if(f.type==='time')return <input type="time" value={value} onChange={e=>set(e.target.value)}/>;
  if(f.type==='datetime')return <input type="datetime-local" value={value} onChange={e=>set(e.target.value)}/>;
  if(['photo','audio','video','signature','file'].includes(f.type))return <input type="file" accept={f.type==='photo'||f.type==='signature'?'image/*':f.type==='audio'?'audio/*':f.type==='video'?'video/*':undefined} capture={f.type==='photo'?'environment':undefined} onChange={async event=>{
   const input=event.currentTarget,file=input.files?.[0];
   input.value='';
   if(!file)return;
   if(file.size>50*1024*1024){setError('Media exceeds the 50 MB upload limit');return}
   try{
    const offlineId=await queueMedia(file,accountScope,offlineKey);
    if(value.offline_media_id)await removeQueuedMedia(value.offline_media_id,accountScope);
    set({offline_media_id:offlineId,name:file.name,content_type:file.type,size_bytes:file.size});
    setNotice('Media encrypted with this account’s offline key and will upload when the interview syncs.');
   }catch(err){setError('Could not save media locally: '+err.message)}
  }}/>;
  if(f.type==='gps')return <div><button type="button" className="secondary" onClick={async()=>{
   if(!navigator.geolocation){setError('This device does not support GPS capture');return}
   setError('');
   setNotice('Capturing a fresh GPS fix…');
   try{
    const position=await captureGpsPosition(navigator.geolocation);
    set(position);
    setNotice(`GPS captured · ±${Math.round(position.accuracy)} m`);
   }catch(error){
    setNotice('');
    setError(error.code===1?'Location permission was denied. Allow location access and try again.':error.code===3?'GPS capture timed out. Move to an area with a clearer signal and try again.':'GPS capture failed. Check location settings and try again.');
   }
  }}>Capture GPS</button>{value&&typeof value==='object'&&Number.isFinite(value.latitude)&&Number.isFinite(value.longitude)&&<small>Captured {new Date(value.captured_at).toLocaleString()} · ±{Math.round(value.accuracy)} m</small>}</div>;
  return <input value={value} onChange={e=>set(e.target.value)} />;
 };
 let offlineMetadataError='';
 let offlineEncryptionConfigured=false;
 if(user&&accountScope){try{offlineEncryptionConfigured=hasOfflineEncryption(localStorage,accountScope)}catch(error){offlineMetadataError=error.message}}
 if(user&&(!offlineKey||offlineKeyScope!==accountScope)){
  if(offlineKeySetup==='checking')return <main className="auth"><section className="auth-card"><h1>Preparing protected offline data</h1><p>CMRG is setting up this account&apos;s device-local offline key. Your key is not sent to the server.</p></section></main>;
  if(offlineKeySetup==='error')return <main className="auth"><section className="auth-card"><h1>Offline key storage unavailable</h1><p className="error">{offlineKeySetupError}</p><p>Offline data has not been changed. Retry in a supported browser on a secure origin.</p><button className="primary wide" onClick={()=>setOfflineKeyRetry(value=>value+1)}>Retry protected setup</button></section></main>;
  if(offlineKeySetup==='prompt'||offlineMetadataError)return <main className="auth"><section className="auth-card"><h1>Unlock existing offline data</h1><p>This browser already has encrypted offline data from before protected key storage was enabled. Enter the existing key once; after the data is successfully opened, CMRG will save it in this browser&apos;s protected key vault. Do not clear browser data or replace the key.</p>{offlineMetadataError&&<p className="error">{offlineMetadataError}</p>}<form onSubmit={unlockOfflineData}><label>Existing offline key<input type="password" autoComplete="off" value={offlinePassphrase} onChange={event=>setOfflinePassphrase(event.target.value)} required minLength={12}/></label>{offlineUnlockError&&<p className="error">{offlineUnlockError}</p>}<button className="primary wide" disabled={offlineUnlocking||Boolean(offlineMetadataError)}>{offlineUnlocking?'Unlocking…':'Unlock and save key securely'}</button></form></section></main>;
  return <main className="auth"><section className="auth-card"><h1>Setting up offline protection</h1><p>Preparing this account&apos;s automatically generated offline key.</p></section></main>;
 }
 if(user&&dataScopeReady!==accountScope)return <main className="auth"><section className="auth-card"><h1>Preparing encrypted account data</h1><p>Opening encrypted offline records and protecting existing account-scoped data.</p></section></main>;
 if(user&&scopeLoadError)return <main className="auth"><section className="auth-card"><h1>Offline records need attention</h1><p className="error">{scopeLoadError}</p><p>For privacy, this account’s offline data was not opened. Do not clear browser storage if it may contain unsynced interviews.</p><button className="secondary" onClick={logout}>Sign out</button></section></main>;
 if(!user&&!showAuth)return <><MarketingLandingPage onLogin={()=>{setMode('login');setShowAuth(true)}} onTry={()=>{setMode('login');setShowAuth(true)}} onCreate={()=>{setMode('register');setShowAuth(true)}}/><IntroSplash/></>;
 if(!user&&showAuth&&!['login','register','enumerator'].includes(mode))return <><AuthenticationPage mode={mode} setMode={setMode} onBack={()=>setShowAuth(false)} email={email} setEmail={setEmail} password={password} setPassword={setPassword} recoveryToken={recoveryToken} onAuthenticate={authenticate} onRequestAccess={requestAccess} onRequestReset={requestPasswordReset} onResetPassword={resetPassword} onResendVerification={resendVerification} onSubmitInformation={submitRequestedInformation} error={error} setError={setError} message={authMessage}/><IntroSplash/></>;
 if(staffInvitationToken)return <StaffInvitationAccept token={staffInvitationToken} api={api} setError={setError} onCancel={()=>setStaffInvitationToken('')} onAccepted={result=>{setStaffInvitationToken('');setEmail(result.email);setMode('login');setAuthMessage(result.message);if(user)setNotice(`Invitation accepted for ${result.email}. Sign out and sign in with that account to use it.`)}}/>;
 if(!user&&showAuth)return <><AuthPage mode={mode} setMode={setMode} onBack={()=>setShowAuth(false)} email={email} setEmail={setEmail} password={password} setPassword={setPassword} fullName={fullName} setFullName={setFullName} orgName={orgName} setOrgName={setOrgName} slug={slug} setSlug={setSlug} phone={phone} setPhone={setPhone} bootstrapToken={bootstrapToken} setBootstrapToken={setBootstrapToken} inviteCode={inviteCode} setInviteCode={setInviteCode} otpCode={otpCode} setOtpCode={setOtpCode} otpSent={otpSent} setOtpSent={setOtpSent} phoneVerified={phoneVerified} setPhoneVerified={setPhoneVerified} requestedRole={requestedRole} setRequestedRole={setRequestedRole} onRequestOtp={requestOtp} onVerifyOtp={verifyOtp} mfaChallenge={mfaChallenge} setMfaChallenge={setMfaChallenge} mfaCode={mfaCode} setMfaCode={setMfaCode} onVerifyMfa={verifyAdminMfa} onAuthenticate={authenticate} onBootstrap={bootstrapOwner} onRequestAccess={requestAccessFromLegacyForm} error={error} setError={setError} message={authMessage}/><IntroSplash/></>;
 if(!user)return <main className="auth"><button className="back-home" onClick={()=>setShowAuth(false)}>← Back to CMRG Data Collect</button><button className="back-home" onClick={()=>setShowAuth(false)}>← Back to CMRG Data Collect</button><section className="auth-card"><div className="brand-mark">C</div><h1>CMRG DATA COLLECT</h1><p>Offline-ready field research platform</p><div className="tabs"><button className={mode==='login'?'active':''} onClick={()=>setMode('login')}>Sign in</button><button className={mode==='register'?'active':''} onClick={()=>setMode('register')}>Create workspace</button><button className={mode==='enumerator'?'active':''} onClick={()=>setMode('enumerator')}>Join as enumerator</button></div>{mode!=='login'&&<><label>Your name<input value={fullName} onChange={e=>setFullName(e.target.value)} placeholder="Full name"/></label>{mode==='register'&&<><label>Organization<input value={orgName} onChange={e=>setOrgName(e.target.value)} placeholder="Company name"/></label><label>Platform bootstrap token (only for the configured platform owner)<input type="password" value={bootstrapToken} onChange={e=>setBootstrapToken(e.target.value)}/></label></>}<label>Workspace URL slug<input value={slug} onChange={e=>setSlug(e.target.value.toLowerCase().replace(/[^a-z0-9-]/g,''))} placeholder="company-name"/></label><label>Phone<input value={phone} onChange={e=>{setPhone(e.target.value);setPhoneVerified(false);setOtpSent(false)}} placeholder="+2348012345678" /></label>{mode==='enumerator'&&<><label>Workspace invitation code<input value={inviteCode} onChange={e=>setInviteCode(e.target.value.toUpperCase())} autoComplete="off"/></label><button className="secondary" type="button" onClick={requestOtp}>Send phone verification code</button>{otpSent&&<><label>SMS verification code<input value={otpCode} onChange={e=>setOtpCode(e.target.value)} inputMode="numeric" maxLength={6}/></label><button className="secondary" type="button" onClick={verifyOtp}>Verify phone</button></>}{phoneVerified&&<p className="success">Phone verified</p>}</>}</>}<label>Email<input type="email" value={email} onChange={e=>setEmail(e.target.value)}/></label><label>Password<input type="password" value={password} onChange={e=>setPassword(e.target.value)}/></label><button className="primary wide" onClick={()=>authenticate(mode==='register'?{organization_name:orgName,organization_slug:slug,full_name:fullName,email,phone,password,bootstrap_token:bootstrapToken}:mode==='enumerator'?{organization_name:'Existing workspace',organization_slug:slug,full_name:fullName,email,phone,password,role:'enumerator',invite_code:inviteCode}:{email,password})}>{mode==='register'?'Create workspace':mode==='enumerator'?'Create enumerator account':'Sign in'}</button>{error&&<p className="error">{error}</p>}<div className="install"><QRCodeSVG value={window.location.origin} size={100}/><span>Scan to open this installable field app on your phone.</span></div></section></main>;
 return <div className="app" style={{'--brand':brand.primary||'#F04E45'}}><header><CmrgBrandLogo compact/><div className="brand-title"><b>{isResearcher?'Survey Design Studio':brand.name||user.organization.name}</b><small>{user.organization.name}</small></div><div className="header-actions"><button title={themeMode==='dark'?'Switch to light mode':'Switch to dark mode'} aria-label={themeMode==='dark'?'Switch to light mode':'Switch to dark mode'} onClick={toggleThemeMode}>{themeMode==='dark'?'☀':'◐'}</button>{isResearcher?<button type="button" onClick={logout}>Sign out</button>:<><button title="Field guide" aria-label="Open field guide" onClick={()=>setShowFieldGuide(true)}>?</button><button title="Sync" onClick={syncAll}>⇅</button><button title="Refresh" onClick={refresh}>↻</button><button title="Menu" onClick={()=>setMenu(!menu)}>⋮</button></>}</div>{menu&&!isResearcher&&<div className="menu"><button onClick={()=>setTab('settings')}>General Settings</button><button onClick={toggleThemeMode}>Appearance: {themeMode==='dark'?'Dark mode':'Light mode'}</button><button onClick={()=>{setShowFieldGuide(true);setMenu(false)}}>Open field guide</button><button onClick={()=>setTab('admin')}>Admin Settings</button><button onClick={async()=>{if(!await persist([],[]))return;try{await clearQueuedMedia(accountScope);setNotice('This account’s encrypted local records and media were cleared')}catch(e){setError(`Records cleared, but queued media could not be cleared: ${e.message}`)}}}>Restore / Clear Local Data</button><button onClick={async()=>{if(selected&&tab==='interview'&&!await saveDraft())return;lockOfflineData();setMenu(false)}}>Lock offline data</button><button onClick={()=>drafts.length?setTab('drafts'):setNotice('No interrupted form found')}>Resume Crashed Form</button><button onClick={()=>setNotice('Local network sync is available when configured by your administrator')}>Local WiFi</button><button onClick={()=>setNotice('CMRG DATA COLLECT PWA v1.4.0')}>About</button><button onClick={logout}>Sign out</button></div>}</header>
 {adminIdleWarning&&<div className="cmrg-idle-warning" role="dialog" aria-modal="true" aria-labelledby="idle-warning-title"><div><h2 id="idle-warning-title">Still working?</h2><p>Your Situation Room session will end in about one minute due to inactivity.</p><div><button className="secondary" onClick={()=>logoutHandler.current?.()}>Sign out</button><button className="primary" onClick={()=>{lastUserActivityAt=Date.now();setAdminIdleWarning(false);api('/api/me').catch(e=>setError(e.message))}}>Stay signed in</button></div></div></div>}
 {!isResearcher&&<div className="gpsbar">{user.role!=='enumerator'?'Location sharing is only used by enumerators':user.tracking_enabled===false?'Location sharing paused':gps?`GPS ${gps.lat.toFixed(5)}, ${gps.lon.toFixed(5)} · ±${Math.round(gps.accuracy)}m${gpsError?` · ${gpsError}`:''}`:gpsError||'Waiting for GPS permission'} <span>{navigator.onLine?'ONLINE':'OFFLINE'}</span></div>}
 <nav>{(isResearcher?[['admin','Survey Design Studio','☷']]:[['home','Home','⌂'],['projects','Projects','▤'],['forms','Questionnaires','☷'],['queue','Upload queue','⇅'],['report','Report incident','⚑'],['review','Submissions','▣'],['situation','Situation Room','◉'],['watch','Virtual Watch','◎'],['admin','Admin','⚙']].filter(([v])=>!['situation','watch'].includes(v)||['supervisor','research_manager','situation_room_officer','org_admin','super_admin','platform_admin'].includes(user.role)).filter(([v])=>v!=='admin'||['org_admin','super_admin','platform_admin'].includes(user.role)).filter(([v])=>v!=='review'||['data_analyst','supervisor','research_manager','situation_room_officer','org_admin','super_admin','platform_admin'].includes(user.role))).map(([v,l,icon])=><button className={tab===v?'selected':''} onClick={async()=>{if(tab==='interview'&&v!=='interview'&&!await saveDraft())return;setTab(v)}} key={v}><span className="app-nav-icon" aria-hidden="true">{icon}</span><span>{l}</span></button>)}</nav>
 <main className="content">{error&&<div className="alert error">{error}<button onClick={()=>setError('')}>×</button></div>}{notice&&<div className="alert">{notice}<button onClick={()=>setNotice('')}>×</button></div>}
 {tab==='home'&&<><h2>Field workspace</h2><p className="muted">Welcome, {user.name}. Account-scoped drafts, questionnaires, and queued media are encrypted using your offline passphrase. Browser storage still cannot protect data from same-origin scripts while unlocked. Unowned legacy data is not loaded.</p><div className="tile-grid">{[['Fill Blank Form',forms.length,'forms'],['Edit Saved Form',drafts.length,'drafts'],['Submission queue',finals.length,'queue'],['Get Blank Form',forms.length,'forms'],['Delete Saved Form',drafts.length+finals.length,'delete']].map(([label,count,action])=><button className="tile" key={label} onClick={async()=>{if(action==='drafts')setTab('drafts');else if(action==='queue')setTab('queue');else if(action==='delete')await persist([],[]);else setTab('forms')}}><b>{label}</b><strong>{count}</strong></button>)}</div><div className="panel"><h3>Install on mobile</h3><p>Open this website on iOS Safari or Android Chrome and choose Add to Home Screen / Install App.</p><QRCodeSVG value={window.location.origin} size={112}/></div></>}
 {tab==='projects'&&<>
  <div className="section-head"><div><h2>Research projects</h2><p className="muted">Create projects, attach questionnaires and assign field teams.</p></div></div>
  {['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)&&<div className="panel"><h3>Create a project</h3><label>Project name<input value={projectName} onChange={e=>setProjectName(e.target.value)} placeholder="e.g. Lagos Retail Audit 2026"/></label><label>Description<textarea rows="3" value={projectDescription} onChange={e=>setProjectDescription(e.target.value)}/></label><div className="builder-controls"><label>Client name<input value={projectClientName} onChange={e=>setProjectClientName(e.target.value)} maxLength={240}/></label><label>Client organisation<input value={projectClientOrganization} onChange={e=>setProjectClientOrganization(e.target.value)} maxLength={240}/></label><label>Client contact<input value={projectClientContact} onChange={e=>setProjectClientContact(e.target.value)} maxLength={240}/></label></div><div className="builder-controls"><label>Start date<input type="date" value={projectStartDate} onChange={e=>setProjectStartDate(e.target.value)}/></label><label>End date<input type="date" value={projectEndDate} onChange={e=>setProjectEndDate(e.target.value)}/></label></div><label>Objectives<textarea rows="3" value={projectObjectives} onChange={e=>setProjectObjectives(e.target.value)} maxLength={2000}/></label><button className="primary" onClick={createProject} disabled={!projectName.trim()}>Create project</button></div>}
  {projects.map(p=><div className="panel" key={p.id}>
   <div className="form-row"><div><b>{p.name}</b><small>{p.project_code} · {p.status} · {new Date(p.created_at).toLocaleDateString()}{p.start_date||p.end_date?` · ${p.start_date||'start not set'} – ${p.end_date||'end not set'}`:''}</small>{p.client_name&&<small>Client: {p.client_name}{p.client_organization?` · ${p.client_organization}`:''}</small>}</div>{['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)?<select aria-label={`Project ${p.name} status`} value={p.status} onChange={e=>api(`/api/projects/${p.id}`,{method:'PATCH',body:JSON.stringify({status:e.target.value})}).then(x=>setProjects(old=>old.map(v=>v.id===p.id?x:v))).catch(err=>setError(err.message))}><option value="draft">Draft</option><option value="active">Active</option><option value="paused">Paused</option><option value="completed">Completed</option><option value="archived">Archived</option></select>:<span>{p.status}</span>}</div>
   <button className="secondary" onClick={()=>{setSelectedProjectId(String(p.id));setTab('admin')}}>Build questionnaire for this project</button>
   <div className="assignment-box">
    <b>Assignments</b>
    {assignments.filter(a=>a.project_id===p.id).map(a=><div key={a.id}>
     <div className="form-row"><div><span>{a.form_title||`Form #${a.form_id}`}</span><small>{a.enumerator_name||`Enumerator #${a.enumerator_id}`} · Version {a.form_version_number||'unavailable'} · {a.status} · Target {a.target_count} · Deadline {a.due_at?new Date(a.due_at).toLocaleString():'not set'}</small></div>{['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)&&a.status!=='completed'&&<div className="actions"><button className="secondary" onClick={()=>updateAssignment(a.id,{status:a.status==='active'?'paused':'active'})}>{a.status==='active'?'Pause':'Activate'}</button><button className="secondary" onClick={()=>updateAssignment(a.id,{status:'completed'})}>Complete assignment</button></div>}</div>
     {['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)&&<AssignmentInstructions assignment={a} api={api} canManage onUpdated={updateAssignmentState} setError={setError} setNotice={setNotice}/>}
    </div>)}
   </div>
   <ProjectOperationsPanel project={p} canManage={['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)} api={api} onProjectUpdated={updated=>setProjects(old=>old.map(item=>item.id===updated.id?updated:item))}/>
  </div>)}
  {['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)&&<div className="panel"><h3>Assign questionnaire to enumerator</h3><p className="muted">Reactivating an existing assignment preserves its pinned questionnaire version. New assignments pin the current published version.</p><label>Research project<select value={selectedProjectId} onChange={e=>{setSelectedProjectId(e.target.value);setAssignmentFormId('');setAssignmentUserId('')}}><option value="">Choose project</option>{projects.map(p=><option key={p.id} value={p.id}>{p.name}</option>)}</select></label><label>Published questionnaire<select value={assignmentFormId} onChange={e=>setAssignmentFormId(e.target.value)}><option value="">Choose questionnaire</option>{forms.filter(f=>!f.project_id||String(f.project_id)===selectedProjectId).map(f=><option key={`${f.id}-${f.version_id}`} value={f.id}>{f.title} · v{f.version_number||1}</option>)}</select></label><label>Enumerator<select value={assignmentUserId} onChange={e=>setAssignmentUserId(e.target.value)}><option value="">Choose enumerator</option>{projectTeamDirectory.filter(u=>u.role==='enumerator'&&u.active).map(u=><option key={u.id} value={u.id}>User #{u.id} · {u.name} · {u.email}</option>)}</select></label><label>Interview target<input type="number" min="0" max="1000000" value={assignmentTarget} onChange={e=>setAssignmentTarget(e.target.value)} placeholder="Optional target count"/></label><label>Assignment deadline<input type="datetime-local" value={assignmentDueAt} onChange={e=>setAssignmentDueAt(e.target.value)}/><small>Deadline is recorded in UTC; late submissions are retained and can be reviewed as overdue.</small></label><button className="primary" disabled={!selectedProjectId||!assignmentFormId||!assignmentUserId} onClick={createAssignment}>Assign questionnaire</button></div>}
  {!projects.length&&<div className="empty">No research projects yet.</div>}
 </>}
 {tab==='admin'&&['org_admin','research_manager','researcher','super_admin','platform_admin'].includes(user.role)&&<>
  {['org_admin','super_admin','platform_admin'].includes(user.role)&&<>
   <StaffDirectoryManager api={api} currentUserId={user.id} onUsersUpdated={setAdminUsers} setError={setError} setNotice={setNotice}/>
   <AccessRequestManager api={api} setError={setError} setNotice={setNotice}/>
  </>}
  {['org_admin','super_admin','platform_admin'].includes(user.role)&&<section className="panel">
   <h3>Offline authenticator (TOTP)</h3>
   <p className="muted">Use Google Authenticator, Authy or another TOTP app. Codes work without email, SMS or network access.</p>
   {totpEnabled?<><p className="success">Two-factor authentication is enabled for this administrator account.</p><label>Current password<input type="password" autoComplete="current-password" value={totpCurrentPassword} onChange={event=>setTotpCurrentPassword(event.target.value)}/></label><label>Authenticator code<input inputMode="numeric" autoComplete="one-time-code" value={totpCode} onChange={event=>setTotpCode(event.target.value)} maxLength={8}/></label><button className="secondary" disabled={!totpCurrentPassword||!totpCode} onClick={disableTotp}>Disable two-factor authentication</button></>:<><label>Current password<input type="password" autoComplete="current-password" value={totpCurrentPassword} onChange={event=>setTotpCurrentPassword(event.target.value)}/></label>{totpSetup?<><div className="totp-setup"><QRCodeSVG value={totpSetup.provisioning_uri} size={180} level="M" aria-label="Authenticator setup QR code"/><p>Scan this code, or enter the secret manually: <code>{totpSetup.secret}</code></p></div><label>Six-digit authenticator code<input inputMode="numeric" autoComplete="one-time-code" value={totpCode} onChange={event=>setTotpCode(event.target.value)} maxLength={6}/></label><button className="primary" disabled={totpCode.length!==6} onClick={confirmTotpSetup}>Confirm and enable</button><button className="auth-secondary-link" onClick={()=>setTotpSetup(null)}>Cancel setup</button></>:<button className="primary" disabled={!totpCurrentPassword} onClick={beginTotpSetup}>Set up authenticator</button>}</>}
   {totpRecoveryCodes.length>0&&<div className="totp-recovery"><h4>Save your one-time recovery codes</h4><p>Each code can be used once. Store them securely; they cannot be viewed again.</p><ul>{totpRecoveryCodes.map(code=><li key={code}><code>{code}</code></li>)}</ul><button className="secondary" onClick={()=>setTotpRecoveryCodes([])}>I saved these codes</button></div>}
  </section>}
  {['org_admin','super_admin','platform_admin'].includes(user.role)&&<section className="panel">
   <div className="section-head"><div><h3>Immutable administrator audit log</h3><p className="muted">Administrative security and data-access events; entries cannot be edited or deleted through the application.</p></div><button className="secondary" onClick={refreshAdminAudit}>Refresh</button></div>
   {adminAuditRows.length?<div className="audit-log-list">{adminAuditRows.map(row=><article key={row.id}><b>{row.action}</b><small>{row.created_at?new Date(row.created_at).toLocaleString():'Time unavailable'} · Actor #{row.actor_id||'system'}{row.resource_type?` · ${row.resource_type} ${row.resource_id}`:''}</small>{row.source_ip_hash&&<small>Source IP fingerprint: {row.source_ip_hash.slice(0,12)}…</small>}</article>)}</div>:<p className="muted">No administrator audit events are available yet.</p>}
  </section>}
  {['org_admin','super_admin','platform_admin'].includes(user.role)&&<section className="panel">
   <h3>Country access restrictions</h3>
   <p className="muted">Default policy: allow Nigeria. Country restrictions remain off until an administrator enables them after configuring a trusted proxy. VPNs, mobile networks and IP geolocation can be inaccurate; verify legitimate access issues before changing policy.</p>
   <label className="required-toggle"><input type="checkbox" checked={countryAccess.enabled} onChange={event=>setCountryAccess(old=>({...old,enabled:event.target.checked}))}/>Enable country restrictions</label>
   <label>Policy mode<select value={countryAccess.mode} onChange={event=>setCountryAccess(old=>({...old,mode:event.target.value}))}><option value="allow">Allow added countries only</option><option value="deny">Deny added countries</option></select></label>
   <label>Countries<select multiple size="8" value={countryAccess.countries} onChange={event=>setCountryAccess(old=>({...old,countries:Array.from(event.target.selectedOptions,option=>option.value)}))}>{countryAccess.available_countries.map(code=><option key={code} value={code}>{countryLabel(code)} ({code})</option>)}</select><small>Hold Ctrl or Command to select multiple countries. Nigeria is selected by default.</small></label>
   <p className="muted">Trusted proxy country header: <code>{countryAccess.country_header}</code> · Proxy configured: {countryAccess.trusted_proxy_configured?'yes':'no'}{countryAccess.emergency_bypass_active?' · Emergency bypass is active':''}</p>
   {countryAccess.emergency_bypass_active&&<p className="error">Country restrictions are currently bypassed by the server recovery setting. Access remains protected by normal account authentication.</p>}
   {!countryAccess.trusted_proxy_configured&&<p className="muted">A trusted proxy must overwrite the country header and its address range must be configured in TRUSTED_PROXY_IPS before restrictions can be enabled.</p>}
   <button className="primary" onClick={saveCountryAccess}>Save country access settings</button>
   <hr/>
   <h4>Temporary verified-account exception</h4>
   <p className="muted">Use only after an administrator verifies a legitimate VPN, travel or mobile-network mismatch. This grants the selected account access from any reported country until expiry; every exception is audited and limited to 30 days.</p>
   <label>Active, verified account<select value={countryExceptionUserId} onChange={event=>setCountryExceptionUserId(event.target.value)}><option value="">Choose account</option>{adminUsers.filter(account=>account.active&&account.email_verified).map(account=><option key={account.id} value={account.id}>{account.name} · {account.email}</option>)}</select></label>
   <label>Exception expires<input type="datetime-local" value={countryExceptionExpiresAt} onChange={event=>setCountryExceptionExpiresAt(event.target.value)}/></label>
   <label>Verification reason<textarea rows="2" maxLength={500} value={countryExceptionReason} onChange={event=>setCountryExceptionReason(event.target.value)} placeholder="Describe the verified travel or network issue"/></label>
   <button className="secondary" disabled={!countryExceptionUserId||!countryExceptionExpiresAt||countryExceptionReason.trim().length<10} onClick={saveCountryAccessException}>Approve temporary exception</button>
   {(countryAccess.exceptions||[]).map(exception=><div className="form-row" key={exception.user_id}><div><b>{exception.name}</b><small>{exception.email} · expires {new Date(exception.expires_at).toLocaleString()} · approved by {exception.approved_by}</small><small>{exception.reason}</small></div><button className="secondary" onClick={()=>revokeCountryAccessException(exception)}>Revoke</button></div>)}
  </section>}
  <div className="section-head"><div><h2>{isResearcher?'Survey Design Studio':'Questionnaire studio'}</h2><p className="muted">Create a versioned questionnaire, attach it to a project, and arrange supported questions and groups.</p></div><span className="builder-tag">VISUAL BUILDER</span></div>
  {canConfigureQuestionnaireAi&&<section className="panel ai-provider-panel">
   <h3>AI Engine / API Key Plugin</h3>
   <p className="muted">Choose a workspace provider. Keys are encrypted in the server’s persistent data vault, never sent back to this browser, and never written to logs. Leave the key blank to keep the saved key or use the server environment default.</p>
   {loadingQuestionnaireAiProvider&&<p className="muted">Loading workspace AI settings…</p>}
   <label>AI provider<select aria-label="AI provider" value={questionnaireAiProvider.provider} onChange={event=>{setQuestionnaireAiApiKey('');setQuestionnaireAiProvider(old=>({...old,provider:event.target.value,model:questionnaireAiDefaultModels[event.target.value]??''}))}}>{questionnaireAiProviders.map(([value,label])=><option key={value} value={value} disabled={value==='custom'&&!questionnaireAiProvider.custom_endpoint_editable}>{label}</option>)}</select></label>
   {questionnaireAiProvider.provider!=='local'&&<label>Model<input aria-label="AI model" value={questionnaireAiProvider.model} onChange={event=>setQuestionnaireAiProvider(old=>({...old,model:event.target.value}))} disabled={!canEditSelectedQuestionnaireAi} maxLength={120} placeholder={questionnaireAiDefaultModels[questionnaireAiProvider.provider]||'Model identifier'}/></label>}
   {questionnaireAiProvider.provider==='custom'&&questionnaireAiProvider.custom_endpoint_editable&&<label>OpenAI-compatible base URL<input aria-label="Custom AI base URL" type="url" value={questionnaireAiProvider.base_url} onChange={event=>setQuestionnaireAiProvider(old=>({...old,base_url:event.target.value}))} maxLength={2048} placeholder="http://localhost:11434/v1"/><small>Use HTTPS for public providers; HTTP is limited to loopback or private-network services such as local Ollama. Add the API base path such as /v1; the server adds /chat/completions.</small></label>}
   {questionnaireAiProvider.provider==='custom'&&!questionnaireAiProvider.custom_endpoint_editable&&<p className="muted">This custom endpoint is managed by a workspace owner; you can generate drafts and test its saved connection but cannot change its settings.</p>}
   {questionnaireAiProvider.provider!=='local'&&<><label>Provider API key<input aria-label="Provider API key" type="password" autoComplete="new-password" value={questionnaireAiApiKey} onChange={event=>setQuestionnaireAiApiKey(event.target.value)} disabled={!canEditSelectedQuestionnaireAi} maxLength={4096} placeholder={questionnaireAiProvider.has_api_key?'Saved key is masked; leave blank to keep it':'Enter provider API key (optional for local custom endpoints)'}/></label><small>{questionnaireAiProvider.has_api_key?`${questionnaireAiProvider.masked_api_key} ${questionnaireAiProvider.key_source==='workspace'?'workspace key saved':'server environment key configured'}`:'No key is currently configured. Without a key, generation uses the built-in offline generator.'}</small></>}
   {questionnaireAiProvider.provider==='local'&&<p className="muted">Free, deterministic rule-based templates. No API key, internet access, or external provider request is needed.</p>}
   <div className="actions">
    <button className="primary" type="button" onClick={()=>saveQuestionnaireAiProvider()} disabled={loadingQuestionnaireAiProvider||savingQuestionnaireAiProvider||!canEditSelectedQuestionnaireAi}>{savingQuestionnaireAiProvider?'Saving…':'Save AI provider settings'}</button>
    <button className="secondary" type="button" onClick={testQuestionnaireAiProvider} disabled={loadingQuestionnaireAiProvider||testingQuestionnaireAiProvider||savingQuestionnaireAiProvider}>{testingQuestionnaireAiProvider?'Testing…':'Test Connection'}</button>
    {questionnaireAiProvider.key_source==='workspace'&&canEditSelectedQuestionnaireAi&&<button className="secondary" type="button" onClick={()=>saveQuestionnaireAiProvider(true)} disabled={loadingQuestionnaireAiProvider||savingQuestionnaireAiProvider}>Clear saved workspace key</button>}
   </div>
   <small>Save settings before testing a changed provider. Provider requests receive your research brief; do not include respondent personal data.</small>
  </section>}
  {isResearcher&&<section className="panel ai-questionnaire-panel"><h3>AI Questionnaire Builder</h3><p className="muted">Describe your research brief, target audience, topics, section count, skip logic, and any GPS or media requirements. Generate with Gemini, Groq, OpenAI, a workspace-approved custom endpoint, or the built-in zero-key offline generator.</p><label>Research brief<textarea aria-label="Research brief" rows="5" maxLength={5000} value={questionnaireBrief} onChange={event=>setQuestionnaireBrief(event.target.value)} placeholder="Create a household health and brand awareness survey in Lagos with demographics, GPS, photo, and audio consent."/></label><small>The brief is sent only to the selected external provider when configured; the built-in generator stays offline. Do not include respondent personal data.</small><button className="primary" type="button" onClick={generateQuestionnaire} disabled={generatingQuestionnaire||questionnaireBrief.trim().length<10}>{generatingQuestionnaire?'Generating questionnaire…':'Generate Questionnaire from Brief'}</button></section>}
  <section className="panel builder-panel">
   <label>Questionnaire title<input aria-label="Questionnaire title" value={title} onChange={event=>setTitle(event.target.value)} maxLength={240}/></label>
   <label>Research project<select aria-label="Research project" value={selectedProjectId} onChange={event=>setSelectedProjectId(event.target.value)}><option value="">Questionnaire library (no project)</option>{projects.map(project=><option key={project.id} value={project.id}>{project.name}</option>)}</select></label>
   <label>Default questionnaire language<input aria-label="Default questionnaire language" value={builderDefaultLanguage} onChange={event=>setBuilderDefaultLanguage(event.target.value)} placeholder="en" maxLength={16}/><small>Use a language code such as en or yo. Missing translations fall back to the base label.</small></label>
   <div className="builder-sections">
    <h3>Sections and repeat groups</h3>
    {builderSections.map(section=><div className="builder-section-row" key={section.id}>
     <label>Section title<input value={section.label} onChange={event=>setBuilderSections(old=>old.map(item=>item.id===section.id?{...item,label:event.target.value}:item))}/></label>
     <label>Group type<select value={section.type||'group'} onChange={event=>setBuilderSections(old=>old.map(item=>item.id===section.id?{...item,type:event.target.value}:item))}><option value="group">Section</option><option value="repeat">Repeat group</option></select></label>
     <label>Parent section<select aria-label={`Parent section for ${section.label}`} value={section.parentId||''} onChange={event=>setBuilderSections(old=>old.map(item=>item.id===section.id?{...item,parentId:event.target.value}:item))}><option value="">Top level</option>{builderSections.filter(parent=>parent.id!==section.id).map(parent=><option key={parent.id} value={parent.id}>{parent.label||'Untitled section'}</option>)}</select></label>
     <label>Show when (relevant)<input aria-label={`Section ${section.label} relevance`} value={section.relevant||''} onChange={event=>setBuilderSections(old=>old.map(item=>item.id===section.id?{...item,relevant:event.target.value}:item))} placeholder="${consent} = 'yes'"/></label>
     {section.type==='repeat'&&<label>Fixed repeat rows<input aria-label={`Fixed repeat rows for ${section.label}`} type="number" min="0" max="100" step="1" inputMode="numeric" value={section.repeat_count??''} onChange={event=>setBuilderSections(old=>old.map(item=>item.id===section.id?{...item,repeat_count:event.target.value}:item))}/><small>Leave blank for enumerator-controlled rows; maximum 100.</small></label>}
     <button className="secondary" type="button" onClick={()=>removeBuilderSection(section.id)}>Remove section</button>
    </div>)}
    <div className="builder-section-add"><label>New section title<input aria-label="New section title" value={builderSectionLabel} onChange={event=>setBuilderSectionLabel(event.target.value)} maxLength={100}/></label><button className="secondary" type="button" onClick={addBuilderSection}>Add section</button></div>
   </div>
   {builderFields.map((field,index)=><article className="builder-field" key={field._builderId} draggable onDragStart={()=>setDraggedBuilderQuestion(index)} onDragOver={event=>event.preventDefault()} onDrop={()=>{if(Number.isInteger(draggedBuilderQuestion)){moveBuilderQuestion(draggedBuilderQuestion,index);setDraggedBuilderQuestion(null)}}} onDragEnd={()=>setDraggedBuilderQuestion(null)}>
    <div className="builder-field-head"><b>Question {index+1}</b><small>Drag to reorder, or use the keyboard controls.</small><div className="builder-field-actions"><button type="button" aria-label={`Move question ${index+1} up`} title="Move up" disabled={index===0} onClick={()=>moveBuilderQuestion(index,index-1)}>↑</button><button type="button" aria-label={`Move question ${index+1} down`} title="Move down" disabled={index===builderFields.length-1} onClick={()=>moveBuilderQuestion(index,index+1)}>↓</button><button type="button" aria-label={`Remove question ${index+1}`} disabled={builderFields.length<=1} onClick={()=>setBuilderFields(old=>old.filter(item=>item._builderId!==field._builderId))}>Remove</button></div></div>
    <div className="builder-controls">
     <label>Question text<input aria-label={`Question ${index+1} text`} value={field.label} onChange={event=>updateBuilderQuestion(field._builderId,{label:event.target.value})} maxLength={500}/></label>
     <label>Hint / interviewer instruction<input aria-label={`Question ${index+1} hint`} value={field.hint||''} onChange={event=>updateBuilderQuestion(field._builderId,{hint:event.target.value})} maxLength={500}/></label>
     <label>Question type<select aria-label={`Question ${index+1} type`} value={field.type} onChange={event=>updateBuilderQuestion(field._builderId,{type:event.target.value,...(event.target.value==='note'?{required:false}:{})})}>{builderQuestionTypes.map(([value,label])=><option key={value} value={value}>{label}</option>)}</select></label>
     <label>Section<select aria-label={`Question ${index+1} section`} value={field.sectionId||''} onChange={event=>updateBuilderQuestion(field._builderId,{sectionId:event.target.value})}><option value="">No section</option>{builderSections.map(section=><option key={section.id} value={section.id}>{section.label||'Untitled section'}</option>)}</select></label>
     {field.type!=='note'&&<label className="required-toggle"><input type="checkbox" checked={Boolean(field.required)} onChange={event=>updateBuilderQuestion(field._builderId,{required:event.target.checked})}/>Required</label>}
    </div>
    <details className="advanced-question-controls"><summary>Logic, validation and translations</summary><div className="builder-controls">
     <label>Show when (relevant)<input aria-label={`Question ${index+1} relevance`} value={field.relevant||''} onChange={event=>updateBuilderQuestion(field._builderId,{relevant:event.target.value})} placeholder="${consent} = 'yes'"/></label>
     <label>Constraint expression<input aria-label={`Question ${index+1} constraint`} value={field.constraint||''} onChange={event=>updateBuilderQuestion(field._builderId,{constraint:event.target.value})} placeholder=". >= 18"/></label>
     <label>Calculation expression<input aria-label={`Question ${index+1} calculation`} value={field.calculation||''} onChange={event=>updateBuilderQuestion(field._builderId,{calculation:event.target.value})} placeholder="${quantity} * ${unit_price}"/></label>
    </div></details>
    <details className="advanced-question-controls">
     <summary>Translations</summary>
     <label>Translated label(s)
      <textarea aria-label={`Question ${index+1} translated labels`} rows={3} value={translationLines(field.label_translations)} onChange={event=>updateBuilderQuestion(field._builderId,{label_translations:parseTranslationLines(event.target.value)})} placeholder={'yo | Oruko ibeere\nha | Tambayar'} />
      <small>One per line: language code | translated text.</small>
     </label>
     <label>Translated hint(s)
      <textarea aria-label={`Question ${index+1} translated hints`} rows={3} value={translationLines(field.hint_translations)} onChange={event=>updateBuilderQuestion(field._builderId,{hint_translations:parseTranslationLines(event.target.value)})} />
     </label>
    </details>
    {['select','select_multiple'].includes(field.type)&&<><label>Answer choices<textarea aria-label={`Question ${index+1} choices`} rows={4} value={(field.choices||[]).map(choice=>`${choice.label} | ${choice.value}`).join('\n')} onChange={event=>{const translations=Object.fromEntries((field.choices||[]).map(choice=>[choice.value,choice.label_translations||{}]));updateBuilderQuestion(field._builderId,{choices:parseChoiceLines(event.target.value,slugify).map(choice=>({...choice,...(translations[choice.value]?{label_translations:translations[choice.value]}:{})}))})}} placeholder={'Yes | yes\nNo | no'}/><small>One choice per line. Use “Label | stored_value” to control the saved value.</small></label><label>Translated choice labels<textarea aria-label={`Question ${index+1} translated choices`} rows={4} value={choiceTranslationLines(field.choices)} onChange={event=>{const translations=parseChoiceTranslationLines(event.target.value);updateBuilderQuestion(field._builderId,{choices:(field.choices||[]).map(choice=>({...choice,...(translations[choice.value]?{label_translations:translations[choice.value]}:{label_translations:{}})}))})}} placeholder={'yes | yo | Bẹẹni'}/><small>One per line: stored_value | language | translated label.</small></label></>}
   </article>)}
   <div className="builder-actions"><button className="secondary" type="button" onClick={addBuilderQuestion}>Add question</button><button className="secondary" type="button" onClick={previewBuilder} disabled={!builderFields.length}>Preview questionnaire</button><button className="primary" type="button" onClick={createFormFromBuilder} disabled={!title.trim()||!builderFields.length}>{editingQuestionnaireDraftId?'Validate and save draft changes':'Validate and create questionnaire draft'}</button></div>
   <details className="advanced-schema"><summary>Advanced: create from questionnaire JSON</summary><p>Use this only for schema constructs not available in the visual controls. The server validates the schema before creation.</p><textarea aria-label="Questionnaire schema JSON" rows={12} value={schemaText} onChange={event=>setSchemaText(event.target.value)}/><button className="secondary" type="button" onClick={createForm}>Validate and create from JSON</button></details>
  </section>
  {isResearcher&&<section className="panel researcher-drafts"><div className="section-head"><div><h3>Your questionnaire drafts</h3><p className="muted">Review, edit, and submit your drafts for Situation Room approval. Drafts are not available to enumerators until approval and publication.</p></div><button className="secondary" type="button" onClick={()=>api('/api/questionnaire-drafts').then(setQuestionnaireDrafts).catch(e=>setError(e.message))}>Refresh drafts</button></div><label className="upload">Import XLSForm / Excel / CSV<input type="file" accept=".xlsx,.xls,.csv" onChange={importFile}/></label>{!questionnaireDrafts.length?<p className="muted">No drafts yet. Generate or import a questionnaire, then save it above.</p>:questionnaireDrafts.map(draft=><article className="form-row" key={draft.id}><div><b>{draft.title}</b><small>Draft #{draft.id} · {draft.status.replaceAll('_',' ')}{draft.project_id?` · Project #${draft.project_id}`:' · Questionnaire library'}</small>{draft.review_note&&<small>Reviewer note: {draft.review_note}</small>}</div>{['draft','changes_requested'].includes(draft.status)&&<div className="actions"><button className="secondary" type="button" onClick={()=>openQuestionnaireDraft(draft)}>Edit in Visual Studio</button><button className="primary" type="button" onClick={()=>submitQuestionnaireDraft(draft)}>Submit for Situation Room Approval</button></div>}{draft.status==='pending_review'&&<small>Submitted for independent review. You will be able to edit it if changes are requested.</small>}{draft.status==='approved'&&<small>Approved. A project manager must publish it before field assignment.</small>}{draft.status==='published'&&<small>Published version record #{draft.published_version_id}</small>}</article>)}</section>}
  <div className="panel"><h3>Questionnaire lifecycle</h3><p>New and imported questionnaires remain drafts until an independent reviewer approves them and a manager publishes them. Only published versions are available for assignment. Review every generated question, choice, and skip rule before submission.</p></div>
 </>}
 {tab==='forms'&&<>
  <div className="section-head"><h2>Questionnaires</h2><label className="upload">Import XLSForm / Excel<input type="file" accept=".xlsx,.xls,.csv" onChange={importFile}/></label></div>
  {user.role==='enumerator'&&assignments.filter(a=>a.instructions).map(assignment=><AssignmentInstructions key={assignment.id} assignment={assignment} api={api} canManage={false} onUpdated={updateAssignmentState} setError={setError} setNotice={setNotice}/>)}
  {forms.length===0&&<p className="muted">No published questionnaires are available for this account.</p>}
  {forms.map(f=><div className="form-row" key={`${f.id}-${f.version_id}-${f.assignment_id||'unassigned'}`}><div><b>{f.title}</b><small>Version {f.version_number||1} · {f.schema?.fields?.length||0} questions {f.project_id?`· Project #${f.project_id}`:'· Library form'}{f.assignment_id?` · Assignment #${f.assignment_id}`:''} {f.geofence_enabled?'· Geofence enabled':''}</small></div><button className="primary" onClick={()=>begin(f)}>Fill form</button>{['org_admin','research_manager','super_admin','platform_admin'].includes(user.role)&&<><button className="secondary" onClick={()=>openFormVersions(f)}>Versions</button><button className="secondary" onClick={()=>download(`/api/forms/${f.id}/versions/${f.version_id}/export.xlsx`)}>Export XLSForm</button></>}</div>)}
  {['supervisor','research_manager','org_admin','super_admin','platform_admin'].includes(user.role)&&<section className="panel">
   <div className="section-head"><div><h3>Questionnaire drafts and review</h3><p className="muted">Drafts are never assignable. A different reviewer must approve before a manager can publish.</p></div><button className="secondary" onClick={()=>api('/api/questionnaire-drafts').then(setQuestionnaireDrafts).catch(e=>setError(e.message))}>Refresh drafts</button></div>
   {!questionnaireDrafts.length&&<p className="muted">No questionnaire drafts in this workspace.</p>}
   {questionnaireDrafts.map(draft=><article className="panel" key={draft.id}>
    <div className="form-row"><div><b>{draft.title}</b><small>Draft #{draft.id} · {draft.status.replaceAll('_',' ')}{draft.project_id?` · Project #${draft.project_id}`:' · Library form'}{draft.base_version_id?` · Based on version record #${draft.base_version_id}`:''}</small></div></div>
    {draft.review_note&&<p className="muted">Review note: {draft.review_note}</p>}
    {draft.created_by===user.id&&['draft','changes_requested'].includes(draft.status)&&<><button className="secondary" onClick={()=>openQuestionnaireDraft(draft)}>Edit draft</button><button className="primary" onClick={()=>submitQuestionnaireDraft(draft)}>Submit for review</button></>}
    {draft.status==='pending_review'&&draft.created_by!==user.id&&<><label>Review note<input value={questionnaireReviewNote} onChange={event=>setQuestionnaireReviewNote(event.target.value)} maxLength={2000}/></label><button className="secondary" disabled={!questionnaireReviewNote.trim()} onClick={()=>reviewQuestionnaireDraft(draft,'request-changes')}>Request changes</button><button className="primary" onClick={()=>reviewQuestionnaireDraft(draft,'approve')}>Approve</button></>}
    {draft.status==='approved'&&['research_manager','org_admin','super_admin','platform_admin'].includes(user.role)&&<button className="primary" onClick={()=>publishQuestionnaireDraft(draft)}>Publish approved questionnaire</button>}
    {draft.status==='published'&&<small>Published version record #{draft.published_version_id} · {draft.published_at?new Date(draft.published_at).toLocaleString():''}</small>}
   </article>)}
  </section>}
  {editingQuestionnaireDraftId&&<section className="panel"><div className="section-head"><h3>Edit questionnaire draft</h3><button className="text-btn" onClick={()=>setEditingQuestionnaireDraftId(null)}>Close</button></div><label>Questionnaire title<input value={title} onChange={event=>setTitle(event.target.value)} maxLength={240}/></label><label>Questionnaire schema JSON<textarea rows="14" value={schemaText} onChange={event=>setSchemaText(event.target.value)}/></label><button className="primary" onClick={saveQuestionnaireDraft}>Validate and save draft</button></section>}
  {editingFormId&&<div className="panel"><div className="section-head"><h3>Create questionnaire revision draft</h3><button className="text-btn" onClick={()=>{setEditingFormId(null);setFormVersions([])}}>Close</button></div><label>Questionnaire title<input value={title} onChange={e=>setTitle(e.target.value)}/></label><label>Schema JSON<textarea rows="14" value={schemaText} onChange={e=>setSchemaText(e.target.value)}/></label><button className="primary" onClick={publishFormVersion}>Save revision draft</button><h4>Published version history</h4>{formVersions.map(version=><div className="form-row" key={version.id}><div><b>Version {version.version_number}{version.current?' · Current':''}</b><small>{version.title} · {new Date(version.created_at).toLocaleString()}</small></div></div>)}</div>}
 </>}
 {tab==='preview'&&previewSchema&&<section className="panel"><div className="section-head"><div><h2>Questionnaire preview</h2><p className="muted">Test relevance, calculations, validation, repeats and translations before submitting this draft for review.</p></div><button className="text-btn" onClick={()=>setTab('admin')}>← Back to studio</button></div>{availableLanguages(previewSchema).length>1&&<label>Preview language<select aria-label="Preview language" value={interviewLanguage||previewSchema.default_language||availableLanguages(previewSchema)[0]} onChange={event=>setInterviewLanguage(event.target.value)}>{availableLanguages(previewSchema).map(language=><option key={language} value={language}>{language}</option>)}</select></label>}{renderSchemaNodes(previewSchema.fields||[],previewSchema.groups||[],previewAnswers,setPreviewAnswers,fieldControl,{},interviewLanguage||previewSchema.default_language,previewSchema)}<div className="actions"><button className="secondary" onClick={()=>{const errors=validateTree(previewSchema,previewAnswers);setNotice(errors.length?errors.slice(0,5).join(' · '):'Preview validation passed for the current answers.')}}>Validate preview answers</button></div></section>}
 {tab==='interview'&&selected&&<><button className="text-btn" onClick={async()=>{if(await saveDraft())setTab('forms')}}>← Save and return to forms</button><h2>{selected.title}</h2>{availableLanguages(selected.schema).length>1&&<label>Interview language<select aria-label="Interview language" value={interviewLanguage||selected.schema.default_language||availableLanguages(selected.schema)[0]} onChange={event=>setInterviewLanguage(event.target.value)}>{availableLanguages(selected.schema).map(language=><option key={language} value={language}>{language}</option>)}</select></label>}<p className="muted">Active interview time: {Math.floor(activeDuration/60)}m {activeDuration%60}s · Encrypted offline autosave is on</p>{renderSchemaNodes(selected.schema?.fields||[],selected.schema?.groups||[],answers,setAnswers,fieldControl,{},interviewLanguage||selected.schema?.default_language,selected.schema)}<div className="actions"><button className="secondary" onClick={saveDraft}>Save draft</button><button className="primary" onClick={finalize}>Finalize interview</button></div></>}
 {tab==='drafts'&&<><h2>Saved drafts</h2>{drafts.map((d,i)=><div className="form-row" key={`${d.formId}-${d.formVersionId||'legacy'}-${i}`}><b>{d.title}</b><small>Last saved {d.updatedAt?new Date(d.updatedAt).toLocaleString():'—'}</small><button onClick={()=>resumeDraft(d)}>Resume</button></div>)}</>}
 {tab==='queue'&&<><div className="section-head"><div><h2>Upload queue</h2><p className="muted">Queued interviews stay on this device until the server confirms receipt. Rejected interviews are preserved and are not retried automatically.</p></div><button className="secondary" onClick={syncAll} disabled={!navigator.onLine}>{navigator.onLine?'Sync queued interviews':'Offline'}</button></div>{finals.length===0?<div className="empty">No finalized interviews are waiting to sync.</div>:finals.map(record=><article className="panel" key={record.instance_id}><div className="form-row"><div><b>{record.title||`Questionnaire #${record.formId}`}</b><small>Interview {record.instance_id} · Captured {record.createdAt?new Date(record.createdAt).toLocaleString():'time unavailable'}</small><small className={record.syncStatus==='needs_attention'?'error':''}>{record.syncStatus==='needs_attention'?`Needs correction: ${record.syncError||'server rejected this interview'}`:record.syncError?`Retry pending: ${record.syncError}`:'Waiting to sync'}</small></div>{record.syncStatus==='needs_attention'&&<button className="primary" onClick={()=>openCorrectionDraft(record)}>Create corrected copy</button>}</div>{record.syncStatus==='needs_attention'&&<p className="muted">The original answer set remains unchanged. A correction uses a new interview ID; GPS answers and the previous device location are cleared. If the rejection concerns the assignment or questionnaire version, ask a supervisor to resolve it before resubmitting.</p>}</article>)}</>}
 {tab==='review'&&['data_analyst','supervisor','research_manager','situation_room_officer','org_admin','super_admin','platform_admin'].includes(user.role)&&<ExportCenter api={api} download={download} setError={setError} setNotice={setNotice} canImport={['data_analyst','research_manager','org_admin','super_admin','platform_admin'].includes(user.role)} onImported={()=>{setSituationRefreshKey(key=>key+1);void loadSubmissions(true)}}/>}
 {tab==='review'&&['data_analyst','supervisor','research_manager','org_admin','super_admin','platform_admin'].includes(user.role)&&<AnalysisCenter api={api} setError={setError}/>}
 {tab==='review'&&<><div className="section-head"><div><h2>Submission review</h2><p className="muted">Review collected interviews, version details, client-reported location evidence and quality flags.</p></div><button className="secondary" onClick={()=>loadSubmissions(true)} disabled={loadingSubmissions}>{loadingSubmissions?'Loading…':'Refresh'}</button></div>{submissions.length===0&&!loadingSubmissions&&<div className="empty">No submissions are available for this workspace.</div>}{submissions.map(submission=><article className="panel" key={submission.id}><div className="form-row"><div><b>{submission.form_title||`Questionnaire #${submission.form_id}`}</b><small>Submission #{submission.id} · Version {submission.form_version_number||'unknown'} · {submission.enumerator_name||`Enumerator #${submission.enumerator_id}`}{submission.enumerator_email?` · ${submission.enumerator_email}`:''}</small><small>Submitted {submission.submitted_at?new Date(submission.submitted_at).toLocaleString():'—'} · Review: {submission.review_status||'pending'} · {submission.geofence_verified?'Server geofence check passed for client-reported location':'Location check needs review'}</small></div><span>{submission.project_id?`Project #${submission.project_id}`:'No project'}</span></div>{submission.quality_flags?.length>0&&<p className="error">Quality flags: {submission.quality_flags.join(', ')}</p>}<p className="muted">GPS (client-reported; not device-attested): {submission.latitude??'—'}, {submission.longitude??'—'} · ±{submission.gps_accuracy??'—'} m · Captured {submission.gps_captured_at?new Date(submission.gps_captured_at).toLocaleString():'—'}</p><details><summary>View interview answers</summary><pre className="answer-preview">{JSON.stringify(submission.answers,null,2)}</pre></details>{submission.review_note&&<p>Reviewer note: {submission.review_note}</p>}{ ['supervisor','research_manager','situation_room_officer','org_admin','super_admin','platform_admin'].includes(user.role)&&<><label>Review note<textarea rows="2" maxLength="2000" value={reviewNotes[submission.id]??submission.review_note??''} onChange={event=>setReviewNotes(old=>({...old,[submission.id]:event.target.value}))}/></label><div className="actions"><button className="secondary" onClick={()=>reviewSubmission(submission,'needs_correction')}>Request correction</button><button className="secondary" onClick={()=>reviewSubmission(submission,'rejected')}>Reject</button><button className="primary" onClick={()=>reviewSubmission(submission,'approved')}>Approve</button></div></>}</article>)}{hasMoreSubmissions&&<button className="secondary" disabled={loadingSubmissions} onClick={()=>loadSubmissions(false)}>{loadingSubmissions?'Loading…':'Load more submissions'}</button>}</>}
 {tab==='report'&&<FieldIncidentReport api={api} assignments={assignments} gps={gps} setError={setError} setNotice={setNotice}/>}
 {tab==='situation'&&<SituationRoom api={api} locations={locations} setLocations={setLocations} refreshKey={situationRefreshKey} canManageProjects={['org_admin','research_manager','platform_admin','super_admin'].includes(user.role)}/>}
 {tab==='watch'&&<><h2>Virtual Watch</h2><p className="muted">Authorised fieldwork supervision. Location collection can be paused by administrators.</p><button className="secondary" onClick={()=>api('/api/virtual-watch').then(setWatchData).catch(e=>setError(e.message))}>Refresh monitoring</button>{watchData?.enumerators?.map(u=><div className="form-row" key={u.user_id}><div><b>{u.name}</b><small>{u.role} · {u.tracking_status} · Last ping: {u.last_seen||'No location yet'} · Interviews: {u.submissions_count}</small>{u.recent_flags?.length>0&&<small className="error">Flags: {u.recent_flags.join(', ')}</small>}</div><span>{u.battery===null?'Battery unknown':`${u.battery}%`}</span></div>)}{watchData?.flagged_submissions?.length>0&&<div className="panel"><h3>Submissions requiring attention</h3>{watchData.flagged_submissions.map(x=><p key={x.id}>#{x.id} · {x.enumerator} · {x.flags.join(', ')}</p>)}</div>}</>}
 {tab==='settings'&&<><h2>General settings</h2><p>Workspace: {user.organization.name}</p><p>Role: {user.role}</p><p>Six-digit field access code: <b>{user.access_code}</b></p><p>Location sharing: <b>{user.tracking_enabled?'Enabled':'Paused'}</b></p><button className="secondary" onClick={()=>api('/api/me/tracking',{method:'PATCH',body:JSON.stringify({enabled:!user.tracking_enabled})}).then(x=>setUser(old=>({...old,tracking_enabled:x.tracking_enabled}))).catch(e=>setError(e.message))}>{user.tracking_enabled?'Pause my location sharing':'Enable my location sharing'}</button><OfflineKeySettings scope={accountScope}/><div className="panel"><h3>Change password</h3><label>Current password<input type="password" value={currentPassword} onChange={e=>setCurrentPassword(e.target.value)}/></label><label>New password<input type="password" value={newPassword} onChange={e=>setNewPassword(e.target.value)}/></label><button className="primary" onClick={changePassword}>Update password</button></div></>}
 </main><footer>CMRG DATA COLLECT · {user.organization.name}{!isResearcher&&` · Offline queue: ${finals.length}`}</footer><HelpAssistant/><FieldGuide open={showFieldGuide&&!isResearcher} onClose={()=>setShowFieldGuide(false)} role={user.role}/><IntroSplash/></div>
}
function slugify(v){return String(v||'').toLowerCase().trim().replace(/[^a-z0-9]+/g,'_').replace(/^_|_$/g,'')}
function translationLines(value){return Object.entries(value||{}).map(([language,text])=>`${language} | ${text}`).join('\n')}
function choiceTranslationLines(choices){return (choices||[]).flatMap(choice=>Object.entries(choice.label_translations||{}).map(([language,text])=>`${choice.value} | ${language} | ${text}`)).join('\n')}
function localizedText(node,key,schema,language){
 const translations=node?.[`${key}_translations`];
 if(language&&translations&&typeof translations==='object'&&typeof translations[language]==='string'&&translations[language].trim())return translations[language];
 const fallbackLanguage=schema?.default_language;
 if(fallbackLanguage&&translations&&typeof translations[fallbackLanguage]==='string'&&translations[fallbackLanguage].trim())return translations[fallbackLanguage];
 return node?.[key]||'';
}
function availableLanguages(schema){
 const languages=new Set();
 const walk=(fields,groups)=>{(fields||[]).forEach(node=>{['label_translations','hint_translations'].forEach(key=>Object.keys(node?.[key]||{}).forEach(language=>languages.add(language)));(node?.choices||[]).forEach(choice=>Object.keys(choice?.label_translations||{}).forEach(language=>languages.add(language)))});(groups||[]).forEach(group=>{Object.keys(group?.label_translations||{}).forEach(language=>languages.add(language));walk(group.fields,group.groups)})};
 walk(schema?.fields,schema?.groups);
 if(schema?.default_language)languages.add(schema.default_language);
 return [...languages].sort();
}
function MarketingLanding({onLogin,onTry,onCreate}){return <div className="marketing"><header className="marketing-nav"><a className="marketing-brand" href="#top"><span className="brand-mark">C</span><span><b>CMRG <em>DATA COLLECT</em></b><small>REAL PEOPLE · REAL DATA</small></span></a><nav><a href="#platform">Platform</a><a href="#workflow">How it works</a><a href="#trust">For research teams</a></nav><div className="marketing-actions"><button className="nav-login" onClick={onLogin}>Sign in</button><button className="nav-cta" onClick={onCreate}>Open console ↗</button></div></header><section className="marketing-hero" id="top"><div className="hero-copy"><div className="eyebrow">COMMUNICATION & MARKETING RESEARCH GROUP</div><h1>Real people.<br/>Real data.<br/><span>Real insights.</span></h1><p>Take every questionnaire from the research desk to the street and back. Build surveys, equip enumerators, supervise fieldwork and turn reliable responses into decisions — even when the network disappears.</p><div className="hero-buttons"><button className="hero-primary" onClick={onCreate}>Build a questionnaire <b>→</b></button><button className="hero-secondary" onClick={onTry}>▯ &nbsp; Try the field app</button></div><div className="hero-proof"><span>● Offline-ready collection</span><span>● Live field supervision</span><span>● Research-grade exports</span></div></div><div className="hero-art"><img className="hero-photo" src="/market-interview.jpg" alt="A field enumerator interviewing a market trader at an outdoor market"/><div className="floating-stat"><b>FIELDWORK, CONNECTED.</b><span>One view from every interview.</span></div></div></section><section className="marketing-metrics"><div><b>01</b><span>Design & publish</span></div><div><b>02</b><span>Collect online or offline</span></div><div><b>03</b><span>Monitor fieldwork live</span></div><div><b>04</b><span>Analyse with confidence</span></div></section><section className="marketing-section" id="platform"><div className="section-kicker">ONE PLATFORM. THE WHOLE RESEARCH CYCLE.</div><h2>From the first question<br/>to the final insight.</h2><div className="feature-grid"><article><i>✳</i><h3>Questionnaire studio</h3><p>Create surveys visually, import XLSForms, add validation, skip logic, calculations, repeat groups and multilingual labels.</p></article><article><i>⌖</i><h3>Field app that works offline</h3><p>Give enumerators assigned forms, GPS capture and secure media collection. Interviews queue safely until connection returns.</p></article><article><i>◉</i><h3>Situation Room</h3><p>See project progress, authorised field locations, submission quality and supervisor alerts in one operational view.</p></article><article><i>▤</i><h3>Research-ready data</h3><p>Review submissions, maintain audit trails and export clean datasets for analysis and reporting.</p></article></div></section><section className="marketing-band" id="workflow"><div><div className="section-kicker">BUILT FOR REAL FIELD CONDITIONS</div><h2>When the signal drops,<br/>the work doesn't stop.</h2><p>CMRG Data Collect is designed for research teams working across busy cities, remote communities and changing network conditions.</p><button className="hero-primary" onClick={onCreate}>Start building <b>→</b></button></div><div className="band-card"><div className="band-card-top"><span>FIELD OPERATIONS</span><span className="live-dot">● LIVE VIEW</span></div><div className="band-map"><div className="map-road road-a"></div><div className="map-road road-b"></div><i className="map-pin pin-a">1</i><i className="map-pin pin-b">2</i><i className="map-pin pin-c">3</i></div><div className="band-card-bottom"><b>Project overview</b><span>Assignments · Submissions · Quality checks</span></div></div></section><section className="marketing-final" id="trust"><div className="section-kicker">POWERED BY CMRG</div><h2>Better fieldwork.<br/><span>Better decisions.</span></h2><p>One connected workspace for questionnaire design, field collection and research operations.</p><button className="hero-primary" onClick={onCreate}>Create your workspace <b>→</b></button></section><footer className="marketing-footer"><b>CMRG DATA COLLECT</b><span>REAL PEOPLE · REAL DATA</span><small>© {new Date().getFullYear()} Communication & Marketing Research Group. All rights reserved.</small></footer></div>}

function RepeatGroup({group,bag,setBag,fieldControl,renderNodes,required,ctx={},language,schema}){
 const fixed=/^\d+$/.test(String(group.repeat_count||'').trim());
 const fixedCount=fixed?Math.min(100,Number(group.repeat_count)):null;
 const dynamic=!fixed&&String(group.repeat_count||'').trim();
 const rows=Array.isArray(bag[group.name])?bag[group.name]:[];
 useEffect(()=>{
  if(dynamic){
   const result=evaluateXls(group.repeat_count,bag,ctx);
   if(result?.__expressionError)return;
   const value=typeof result==='number'?result:Number(result);
   if(!Number.isFinite(value)||value<0||value!==Math.floor(value)||value>100)return;
   const count=Math.floor(value);
   setBag(old=>{
    const current=Array.isArray(old[group.name])?old[group.name]:[];
    if(current.length===count)return old;
    if(current.length>count)return {...old,[group.name]:current.slice(0,count)};
    return {...old,[group.name]:[...current,...Array.from({length:count-current.length},()=>({}))]};
   });
  }else if(fixedCount!==null&&fixedCount<=100){
   setBag(old=>{
    const current=Array.isArray(old[group.name])?old[group.name]:[];
    if(current.length===fixedCount)return old;
    return {...old,[group.name]:current.length>fixedCount?current.slice(0,fixedCount):[...current,...Array.from({length:fixedCount-current.length},()=>({}))]};
   });
  }
 },[dynamic,fixedCount,group.repeat_count,group.name,bag,setBag]); // eslint-disable-line react-hooks/exhaustive-deps
 if(dynamic){
  const dynamicResult=evaluateXls(group.repeat_count,bag,ctx);
  if(dynamicResult?.__expressionError||typeof dynamicResult==='undefined'||dynamicResult===null||dynamicResult==='')return <section className="repeat" key={group.name}><h3>{group.label}</h3><p className="error">This dynamic repeat count could not be evaluated; interviews cannot be submitted.</p></section>;
  const dynamicValue=typeof dynamicResult==='number'?dynamicResult:Number(dynamicResult);
  if(!Number.isFinite(dynamicValue)||dynamicValue<0||dynamicValue!==Math.floor(dynamicValue)||dynamicValue>100)return <section className="repeat" key={group.name}><h3>{group.label}</h3><p className="error">This repeat count is invalid or exceeds the 100-row limit; interviews cannot be submitted.</p></section>;
 }
 return <section className="repeat" key={group.name}>
  <h3>{localizedText(group,'label',schema,language)}{required?' *':''}</h3>
  {rows.map((row,i)=><div className="repeat-row" key={i}>
   <div className="repeat-row-head"><b>Entry {i+1}</b>{!fixed&&<button type="button" className="text-btn" onClick={()=>setBag(old=>({...old,[group.name]:((old[group.name]||[])).filter((_,j)=>j!==i)}))}>Remove</button>}</div>
   {renderNodes(group.fields,group.groups,row,(nextRow)=>setBag(old=>({...old,[group.name]:((old[group.name]||[])).map((r,j)=>j===i?nextRow(r):r)})),fieldControl,{...ctx,position:i+1,parentAnswers:{...(ctx.parentAnswers||{}),...bag}},language)}
  </div>)}
  {!fixed&&rows.length<100&&<button type="button" className="secondary" onClick={()=>setBag(old=>({...old,[group.name]:[...(old[group.name]||[]),{}]}))}>+ Add {localizedText(group,'label',schema,language)||'entry'}</button>}
 </section>;
}

function initialAnswers(schema){const bag={};const seed=(groups,target)=>{for(const g of groups||[]){if(g.type==='repeat'){const raw=String(g.repeat_count||'').trim();const parsed=/^\d+$/.test(raw)?Number(raw):0;const count=Math.min(100,Math.max(0,parsed));target[g.name]=Array.from({length:count},()=>{const row={};seed(g.groups,row);return row;});}else seed(g.groups,target);}};seed(schema?.groups,bag);return bag;}
function validateTree(schema,answers){
 const errors=[];
 const walk=(fields,groups,bag,ctx={})=>{
  for(const f of fields||[]){
   if(f.relevant){
    const relevance=evaluateXls(f.relevant,bag,ctx);
    if(relevance?.__expressionError){errors.push(`Relevance for ${f.label||f.name} could not be evaluated: ${relevance.__expressionError}`);continue;}
    if(!isRelevant(f,bag,ctx))continue;
   }
   const error=validateField(f,bag[f.name],bag,ctx);
   if(error)errors.push(error);
  }
  for(const g of groups||[]){
   if(g.relevant){
    const relevance=evaluateXls(g.relevant,bag,ctx);
    if(relevance?.__expressionError){errors.push(`Group ${g.label||g.name} relevance could not be evaluated: ${relevance.__expressionError}`);continue;}
    if(!isRelevant(g,bag,ctx))continue;
   }
   let required=Boolean(g.required);
   if(g.required_expression){
    const condition=evaluateXls(g.required_expression,bag,ctx);
    if(condition?.__expressionError){errors.push(`Required rule for ${g.label||g.name} could not be evaluated: ${condition.__expressionError}`);continue;}
    required=required||truth(condition);
   }
   if(g.type==='repeat'){
    if(g.repeat_count&&!/^\d+$/.test(String(g.repeat_count)))errors.push(`${g.label}: dynamic repeat counts are not supported`);
    if(required&&rows.length===0)errors.push(`${g.label||g.name} is required`);
    if(g.repeat_count&&/^\d+$/.test(String(g.repeat_count))&&Number(g.repeat_count)>rows.length)errors.push(`${g.label}: expected at least ${g.repeat_count} repeat entries`);
    rows.forEach((row,i)=>walk(g.fields,g.groups,row,{...ctx,position:i+1,parentAnswers:{...(ctx.parentAnswers||{}),...bag}}));
   }else walk(g.fields,g.groups,bag,ctx);
  }
 };
 walk(schema?.fields,schema?.groups,answers);
 return errors;
}
function renderSchemaNodes(fields,groups,bag,setBag,fieldControl,ctx={},language=null,schema={}) {
 const mixedLayout=(fields||[]).length>0&&(groups||[]).length>0;
 const mixedNodes=[...(fields||[]),...(groups||[])];
 const hasUniqueSourceOrder=mixedNodes.every(node=>Number.isInteger(node?.source_order))&&new Set(mixedNodes.map(node=>node.source_order)).size===mixedNodes.length;
 if(mixedLayout&&!hasUniqueSourceOrder){
  return <section className="panel"><p className="error">Mixed field/group layouts without source-order metadata are not supported safely. Interviews cannot be submitted until the form is re-imported or updated.</p></section>;
 }
 const nodes=mixedLayout?[...(fields||[]).map(node=>({_nodeList:'fields',nodes:[node],source_order:node.source_order})),...(groups||[]).map(node=>({_nodeList:'groups',nodes:[node],source_order:node.source_order}))].sort((a,b)=>a.source_order-b.source_order):[{_nodeList:'fields',nodes:fields||[]},{_nodeList:'groups',nodes:groups||[]}];
 return <>
  {nodes.flatMap(entry=>{
   if(entry._nodeList==='fields')return (entry.nodes||[]).map(f=>{
   if(!isRelevant(f,bag,ctx))return null;
   const conditionallyRequired=f.required_expression&&truth(evaluateXls(f.required_expression,bag,ctx));
    if(f.type==='note')return <div className="question" key={f.name}><b>{localizedText(f,'label',schema,language)}</b>{f.hint&&<small>{localizedText(f,'hint',schema,language)}</small>}</div>;
   if(f.type==='calculated'&&f.calculation){
    const value=evaluateXls(f.calculation,bag,ctx);
    return <div className="question" key={f.name}><b>{localizedText(f,'label',schema,language)}</b><output>{String(value??'')}</output></div>;
   }
   return <label className="question" key={f.name}>{localizedText(f,'label',schema,language)}{f.required||conditionallyRequired?' *':''}{f.hint&&<small>{localizedText(f,'hint',schema,language)}</small>}{fieldControl(f,bag,setBag,ctx,language,schema)}</label>;
  });
  if(entry._nodeList==='groups')return (entry.nodes||[]).map(g=>{
   if(g.relevant&&!isRelevant(g,bag,ctx))return null;
   const conditionallyRequired=g.required_expression&&truth(evaluateXls(g.required_expression,bag,ctx));
   if(g.type==='repeat'){
    return <RepeatGroup key={g.name} group={g} bag={bag} setBag={setBag} fieldControl={fieldControl} renderNodes={renderSchemaNodes} required={g.required||conditionallyRequired} ctx={ctx} language={language} schema={schema}/>;
   }
   return <section className="panel" key={g.name}><h3>{localizedText(g,'label',schema,language)}{g.required||conditionallyRequired?' *':''}</h3>{renderSchemaNodes(g.fields,g.groups,bag,setBag,fieldControl,ctx,language,schema)}</section>;
  })})}
 </>;
}
async function download(path){const r=await fetch(API+path,{credentials:'include',headers:token()?{Authorization:'Bearer '+token()}:{}});if(!r.ok){let message=`Export failed (${r.status})`;try{const body=await r.json();if(typeof body.detail==='string')message=body.detail}catch{}alert(message);return}const blob=await r.blob();const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;const format=path.split('?')[0].split('.').pop();const filename=r.headers.get('content-disposition')?.match(/filename="([A-Za-z0-9._-]+)"/)?.[1];a.download=filename||({csv:'field-submissions.csv',xlsx:'field-submissions.xlsx',json:'field-submissions.json',geojson:'field-submissions.geojson',xml:'field-submissions.xml'})[format]||'field-submissions.csv';a.click();URL.revokeObjectURL(url)}
