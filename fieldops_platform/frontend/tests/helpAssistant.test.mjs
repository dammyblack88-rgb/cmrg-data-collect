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

test('assistant returns a bounded fallback and handles blank input', () => {
  assert.match(answerHelpQuestion('What is the weather on Mars?'), /help library is limited/);
  assert.match(answerHelpQuestion('Can you give me information about permissions?'), /help library is limited/);
  assert.match(answerHelpQuestion('   '), /Type a question/);
});
