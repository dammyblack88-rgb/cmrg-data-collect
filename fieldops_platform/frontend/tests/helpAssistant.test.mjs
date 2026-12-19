import assert from 'node:assert/strict';
import test from 'node:test';
import { answerHelpQuestion } from '../src/helpAssistant.js';

test('assistant gives local questionnaire publishing guidance', () => {
  const answer = answerHelpQuestion('How do I create a survey and publish it?');
  assert.match(answer, /Questionnaire Studio/);
  assert.match(answer, /independent reviewer/);
});

test('assistant gives offline queue and audio review guidance', () => {
  assert.match(answerHelpQuestion('What happens to interviews when offline?'), /sync when connectivity returns/);
  assert.match(answerHelpQuestion('How can I transcribe an audio recording?'), /local transcription/);
});

test('welcome assistant explains the end-to-end workflow and supported areas', () => {
  const workflow = answerHelpQuestion('How does the platform work?');
  assert.match(workflow, /create a research project/);
  assert.match(workflow, /assign it to enumerators/);
  assert.match(workflow, /review submissions and media/);

  const features = answerHelpQuestion('What features does CMRG have?');
  assert.match(features, /offline field interviews/);
  assert.match(features, /ZIP exports/);
});

test('welcome assistant gives safe GPS, media and account-access guidance', () => {
  assert.match(answerHelpQuestion('Can GPS stop an interview outside its assigned area?'), /server checks the submitted coordinates/);
  assert.match(answerHelpQuestion('How do I take a photo offline?'), /queued media can wait for connectivity/);
  assert.match(answerHelpQuestion('How can I join my workspace?'), /administrator to approve/);
});

test('assistant returns a bounded fallback and handles blank input', () => {
  assert.match(answerHelpQuestion('What is the weather on Mars?'), /help library is limited/);
  assert.match(answerHelpQuestion('Can you give me information about permissions?'), /help library is limited/);
  assert.match(answerHelpQuestion('   '), /Type a question/);
});
