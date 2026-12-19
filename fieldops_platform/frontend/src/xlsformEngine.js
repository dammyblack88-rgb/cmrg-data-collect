/* Safe, deliberately bounded XLSForm expression evaluator. Supports common XPath/XLSForm
 * operators and functions without eval()/Function(). Unknown functions fail closed. */
const tokenise = (input) => {
  const s = String(input ?? '').replace(/(\$\{[^}]+\})\s*-\s*(?=\$\{[^}]+\}|\d|\()/g,'$1 - ').replace(/\$\{([^}]+)\}/g, (_, ref) => ref.split('/').filter(Boolean).pop() || ref).replace(/\/data\//g, '');
  const out=[]; let i=0;
  while(i<s.length){ if(/\s/.test(s[i])){i++;continue;} const rest=s.slice(i);
    const m=rest.match(/^(\d+(?:\.\d+)?)|^("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|^(<=|>=|!=|==|[().+*/,<>=-])|^([A-Za-z_][\w.-]*)/);
    if(!m) throw new Error(`Unsupported expression near: ${rest.slice(0,18)}`);
    const raw=m[0]; out.push({v:raw,t:/^\d/.test(raw)?'num':/^["']/.test(raw)?'str':/^[A-Za-z_]/.test(raw)?'id':'op'}); i+=raw.length;
  } return out;
};
const precedence={or:1,and:2,'=':3,'==':3,'!=':3,'<':3,'>':3,'<=':3,'>=':3,'+':4,'-':4,'*':5,div:5,mod:5};
function parse(source, answers, context={}){
 const ts=tokenise(source);let p=0;const peek=()=>ts[p]?.v;const take=()=>ts[p++];
 const primary=()=>{const t=take();if(!t)throw Error('Unexpected end of expression');
  if(t.v==='.')return context.value??'';
  if(t.v==='('){const x=expr(0);if(take()?.v!==')')throw Error('Missing )');return x;}
  if(t.v==='-'||t.v==='+'){const n=primary();return t.v==='-'?-Number(n):Number(n);}
  if(t.t==='num')return Number(t.v);if(t.t==='str')return t.v.slice(1,-1).replace(/\\([\\"'])/g,'$1');
  if(t.t==='id'){
   const name=t.v.toLowerCase(); if(peek()==='('){take();const args=[];if(peek()!==')'){do{args.push(expr(0));if(peek()!==',')break;take();}while(true);}if(take()?.v!==')')throw Error('Missing function )');return fn(name,args,answers,context);}
   if(name==='true')return true;if(name==='false')return false;if(name==='true()'||name==='false()')return name==='true()';
   if(name==='position')return context.position||1; if(name==='today')return new Date().toISOString().slice(0,10);
   return answers[t.v] ?? answers[t.v.replace(/^\.\//,'')] ?? '';
  } throw Error(`Unexpected token ${t.v}`);
 };
 const expr=min=>{let left=primary();while(p<ts.length){const op=peek();const pr=precedence[op];if(pr===undefined||pr<min)break;take();const right=expr(pr+1);left=apply(op,left,right);}return left;};
 const value=expr(0);if(p!==ts.length)throw Error(`Unexpected token ${peek()}`);return value;
}
export function truth(v){if(v&&typeof v==='object'&&v.__expressionError)return false;if(Array.isArray(v))return v.length>0;if(typeof v==='string')return v!==''&&v!=='0'&&v.toLowerCase()!=='false';return Boolean(v);}
function fn(n,a,ans,ctx){const x=a[0],s=String(x??'');switch(n){
 case 'if':return truth(x)?a[1]:a[2];case 'not':return !truth(x);case 'true':return true;case 'false':return false;case 'position':return ctx.position||1;case 'selected':return (Array.isArray(x)?x:String(x??'').split(/\s+/)).includes(String(a[1]??''));
 case 'count':return Array.isArray(x)?x.length:(x===''?0:String(x).trim().split(/\s+/).length);case 'string':return String(x??'');case 'boolean':return truth(x);case 'empty':return x===undefined||x===null||x==='';
 case 'string-length':return s.length;case 'contains':return s.includes(String(a[1]??''));case 'starts-with':return s.startsWith(String(a[1]??''));case 'ends-with':return s.endsWith(String(a[1]??''));
 case 'concat':return a.map(v=>String(v??'')).join('');case 'number':return Number(x)||0;case 'int':return Math.trunc(Number(x)||0);case 'round':return Number(Number(x).toFixed(a[1]??0));case 'floor':return Math.floor(Number(x));case 'ceiling':return Math.ceil(Number(x));
 case 'min':return Math.min(...a.map(Number));case 'max':return Math.max(...a.map(Number));case 'abs':return Math.abs(Number(x));case 'normalize-space':return s.trim().replace(/\s+/g,' ');case 'lower-case':return s.toLowerCase();case 'upper-case':return s.toUpperCase();
 case 'regex':try{return new RegExp(String(a[1]??'')).test(s);}catch{return false;}case 'coalesce':return a.find(v=>v!==''&&v!==null&&v!==undefined)??'';
 case 'today':return new Date().toISOString().slice(0,10);case 'date':return String(x??'').slice(0,10);case 'now':return new Date().toISOString();case 'uuid':return crypto.randomUUID();case 'once':return x;
 case 'selected-at':return (Array.isArray(x)?x:[])[Number(a[1])-1]??'';case 'substring':return s.substring(Number(a[1])-1,a[2]===undefined?undefined:Number(a[1])-1+Number(a[2]));case 'substring-before':return s.split(String(a[1]??''))[0];case 'substring-after':return s.includes(String(a[1]??''))?s.slice(s.indexOf(String(a[1]))+String(a[1]).length):'';
 default:throw Error(`Unsupported XLSForm function: ${n}`);
}}
function equalValues(a,b){if(String(a)===String(b))return true;if(a===null||a===undefined||b===null||b===undefined||String(a).trim()===''||String(b).trim()==='')return false;const na=Number(a),nb=Number(b);return Number.isFinite(na)&&Number.isFinite(nb)&&na===nb;}
function apply(op,a,b){switch(op){case 'or':return truth(a)||truth(b);case 'and':return truth(a)&&truth(b);case '=':case '==':return equalValues(a,b);case '!=':return !equalValues(a,b);case '<':return Number(a)<Number(b);case '>':return Number(a)>Number(b);case '<=':return Number(a)<=Number(b);case '>=':return Number(a)>=Number(b);case '+':return Number(a)+Number(b);case '-':return Number(a)-Number(b);case '*':return Number(a)*Number(b);case 'div':return Number(a)/Number(b);case 'mod':return Number(a)%Number(b);}}
export function evaluateXls(expression, answers, context={}){if(!expression||!String(expression).trim())return true;try{const scope=context?.parentAnswers?{...context.parentAnswers,...answers}:answers;return parse(String(expression).replace(/^\s*=\s*/,''),scope,context);}catch(error){return {__expressionError:error.message};}}
export function isRelevant(field,answers,context){if(!field?.relevant||!String(field.relevant).trim())return true;const result=evaluateXls(field.relevant,answers,context);return !(result&&result.__expressionError)&&(result===true||truth(result));}
export function validateField(field,value,answers,context){if(field?.relevant&&String(field.relevant).trim()){const relevant=evaluateXls(field.relevant,answers,context);if(relevant?.__expressionError)return `Relevance for ${field.label||field.name} could not be evaluated: ${relevant.__expressionError}`;if(!(relevant===true||truth(relevant)))return null;}let required=Boolean(field?.required);if(field?.required_expression){const condition=evaluateXls(field.required_expression,answers,context);if(condition?.__expressionError)return `Required rule for ${field.label||field.name} could not be evaluated: ${condition.__expressionError}`;required=required||truth(condition);}if(required&&(value===undefined||value===null||value===''))return field.required_message||`${field.label||field.name} is required`;if(value!==''&&value!==undefined&&field.constraint){const ok=evaluateXls(field.constraint,{...answers,[field.name]:value},{...context,value});if(ok?.__expressionError)return `Constraint for ${field.label||field.name} could not be evaluated: ${ok.__expressionError}`;if(!(ok===true||truth(ok)))return field.constraint_message||`${field.label||field.name} is invalid`;}return null;}
export function calculateFields(nodes,answers,context={},groups=[]){const next={...answers};const walk=(fields,groups,bag,ctx)=>{for(const f of fields||[]){if(f.type==='calculated'&&f.calculation){const v=evaluateXls(f.calculation,bag,ctx);if(!v?.__expressionError)bag[f.name]=v;}}for(const g of groups||[]){if(g.type==='repeat'){bag[g.name]=(bag[g.name]||[]).map((row,i)=>{const copy={...row};walk(g.fields,g.groups,copy,{...ctx,position:i+1,parentAnswers:{...(ctx.parentAnswers||{}),...bag}});return copy;});}else walk(g.fields,g.groups,bag,ctx);}};walk(nodes,groups,next,context);return next;}
