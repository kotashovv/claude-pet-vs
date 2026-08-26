'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { classifyTail, detectStatus, extractLatestAssistantText, extractQuestion } = require('../src/status-detector');

test('recognizes a user prompt as thinking', () => {
  assert.equal(classifyTail('{"type":"user","message":{"role":"user"}}'), 'thinking');
});

test('recognizes tool activity as working', () => {
  assert.equal(classifyTail('{"type":"assistant","content":[{"type":"tool_use"}]}'), 'working');
});

test('recognizes a tool result as celebrate', () => {
  assert.equal(classifyTail('{"type":"user","content":[{"type":"tool_result"}]}'), 'celebrate');
});

test('does not confuse is_error false with an error', () => {
  assert.equal(classifyTail('{"type":"user","content":[{"type":"tool_result","is_error":false}]}'), 'celebrate');
});

test('recognizes errors', () => {
  assert.equal(classifyTail('{"type":"result","subtype":"error","is_error":true}'), 'error');
});

test('falls back safely for incomplete JSONL tails', () => {
  assert.equal(classifyTail('{not complete'), 'working');
});

test('extracts an AskUserQuestion prompt', () => {
  const line = JSON.stringify({
    type: 'assistant',
    message: { role: 'assistant', content: [{
      type: 'tool_use', name: 'AskUserQuestion',
      input: { questions: [{ question: 'Какой вариант выбрать?' }] }
    }] }
  });
  assert.equal(extractQuestion(line), 'Какой вариант выбрать?');
});

test('does not repeat a question after its tool result', () => {
  const question = JSON.stringify({
    type: 'assistant',
    message: { role: 'assistant', content: [{
      type: 'tool_use', name: 'AskUserQuestion',
      input: { questions: [{ question: 'Продолжить?' }] }
    }] }
  });
  const answer = JSON.stringify({
    type: 'user',
    message: { role: 'user', content: [{ type: 'tool_result', content: 'Да' }] }
  });
  assert.equal(extractQuestion(`${question}\n${answer}`), '');
});

test('extracts the latest assistant report text', () => {
  const earlier = JSON.stringify({ type: 'assistant', message: { role: 'assistant', content: [{ type: 'text', text: 'Старый ответ' }] } });
  const latest = JSON.stringify({ type: 'assistant', message: { role: 'assistant', content: [{ type: 'text', text: 'Задача успешно завершена' }] } });
  assert.equal(extractLatestAssistantText(`${earlier}\n${latest}`), 'Задача успешно завершена');
});

test('counts recently active main and subagent sessions', t => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'claude-pet-agents-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  const now = Date.now();
  for (let index = 0; index < 3; index++) {
    const file = path.join(root, `agent-${index}.jsonl`);
    fs.writeFileSync(file, '{"type":"assistant","message":{"role":"assistant"}}');
    fs.utimesSync(file, new Date(now), new Date(now));
  }
  const old = path.join(root, 'old-agent.jsonl');
  fs.writeFileSync(old, '{}');
  fs.utimesSync(old, new Date(now - 60000), new Date(now - 60000));

  assert.equal(detectStatus({ root, now, activeMs: 4000, sleepMs: 90000 }).agentCount, 3);
});
