import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {evaluateXls,isRelevant,validateField,calculateFields} from '../src/xlsformEngine.js';
const sharedVectors=JSON.parse(readFileSync(new URL('../../shared_fixtures/questionnaire_expression_vectors.json',import.meta.url),'utf8'));
const complexSchema=JSON.parse(readFileSync(new URL('../../shared_fixtures/complex_questionnaire_schema.json',import.meta.url),'utf8'));
test('matches shared questionnaire expression vectors',()=>{for(const vector of sharedVectors.vectors){const context={position:vector.position??1};if(Object.hasOwn(vector,'current_value'))context.value=vector.current_value;assert.deepEqual(evaluateXls(vector.expression,vector.answers,context),vector.expected,vector.name)}});
test('fails closed for expressions outside the shared questionnaire subset',()=>{for(const expression of sharedVectors.unsupported_expressions){assert.equal(typeof evaluateXls(expression,{}).__expressionError,'string',expression)}});
test('evaluates relevance and boolean operators',()=>assert.equal(evaluateXls('${age} >= 18 and ${consent} = "yes"',{age:20,consent:'yes'}),true));
test('supports not and selected',()=>{assert.equal(evaluateXls('not(${consent} = "no")',{consent:'yes'}),true);assert.equal(evaluateXls('selected(${products}, "tea")',{products:['tea','coffee']}),true)});
test('supports calculation functions',()=>assert.equal(evaluateXls('round(${price} * ${quantity}, 2)',{price:2.5,quantity:4}),10));
test('parses subtraction between adjacent question references',()=>assert.equal(evaluateXls('${left}-${right}',{left:9,right:4}),5));
test('required validation is applied',()=>assert.match(validateField({name:'name',label:'Name',required:true},'',{}),/required/i));
test('dynamic required expressions are evaluated and unsupported rules fail closed',()=>{assert.match(validateField({name:'details',label:'Details',required_expression:'${consent} = "yes"'},'',{consent:'yes'}),/required/i);assert.equal(validateField({name:'details',required_expression:'${consent} = "yes"'},'',{consent:'no'}),null);assert.match(validateField({name:'details',required_expression:"pulldata('x', 'y')"},'',{}),/Required rule.*could not be evaluated/i)});
test('irrelevant field is not required',()=>assert.equal(validateField({name:'age',required:true,relevant:'${consent} = "yes"'},'',{consent:'no'}),null));
test('calculated fields populate answers',()=>assert.equal(calculateFields([{name:'total',type:'calculated',calculation:'${price} * ${qty}'}],{price:5,qty:3}).total,15));
test('supports current-question constraints using dot',()=>assert.equal(evaluateXls('. >= 18',{age:22},{value:22}),true));
test('supports cascading choice filters',()=>assert.equal(evaluateXls('${state} = "lagos"',{state:'lagos',district:'ikeja'}),true));
test('does not treat empty and numeric zero as equal',()=>assert.equal(evaluateXls('${answer} = 0',{answer:''}),false));
test('does not silently pass unsupported relevance expressions',()=>{const f={name:'q',label:'Question',relevant:'unsupported-axis::value',required:true};assert.equal(isRelevant(f,{},{}),false);assert.match(validateField(f,'',{},{}),/Relevance.*could not be evaluated/i)});
test('does not silently pass unsupported constraint expressions',()=>{const f={name:'age',label:'Age',constraint:'unknown-function(.)'};assert.match(validateField(f,12,{age:12},{}),/Constraint.*could not be evaluated/i)});
test('handles nested repeat calculation rows independently',()=>{const schema=[{name:'sum',type:'calculated',calculation:'${a} + ${b}'}];const result=calculateFields([], {household:[{a:2,b:3},{a:4,b:5}]},{},[{name:'household',type:'repeat',fields:schema,groups:[]}]);assert.deepEqual(result.household,[{a:2,b:3,sum:5},{a:4,b:5,sum:9}]);});
test('resolves parent question references inside repeat rows',()=>{const result=calculateFields([],{consent:'yes',household:[{age:22},{age:16}]},{},[{name:'household',type:'repeat',fields:[{name:'eligible',type:'calculated',calculation:'if(${consent} = "yes" and ${age} >= 18, 1, 0)'}],groups:[]}]);assert.deepEqual(result.household,[{age:22,eligible:1},{age:16,eligible:0}]);});
test('normalises absolute data paths to question names',()=>assert.equal(evaluateXls('${/data/household/age} >= 18',{age:20}),true));
test('executes logic and calculations in the representative nested questionnaire fixture',()=>{
 assert.equal(complexSchema.groups[0].groups[0].type,'repeat');
 assert.equal(evaluateXls(complexSchema.groups[0].relevant,{consent:'yes'}),true);
 assert.equal(evaluateXls(complexSchema.groups[0].groups[0].repeat_count,{purchase_count:2}),2);
 const result=calculateFields(complexSchema.fields,{
  consent:'yes',purchase_count:2,respondent_age:30,
  purchases:[{brand:'cmrg',unit_price:2.5,quantity:4},{brand:'other',unit_price:3,quantity:2}],
 },{},complexSchema.groups);
 assert.deepEqual(result.purchases.map(row=>row.total_cost),[10,6]);
 assert.equal(evaluateXls(complexSchema.groups[0].groups[0].fields[4].relevant,{brand:'cmrg'}),true);
});
