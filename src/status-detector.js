'use strict';

const fs = require('fs');
const path = require('path');

function collectJsonlFiles(root, result = [], depth = 0) {
  if (!root || depth > 5) return result;
  let entries;
  try {
    entries = fs.readdirSync(root, { withFileTypes: true });
  } catch {
    return result;
  }

  for (const entry of entries) {
    const fullPath = path.join(root, entry.name);
    if (entry.isDirectory()) collectJsonlFiles(fullPath, result, depth + 1);
    else if (entry.isFile() && entry.name.endsWith('.jsonl')) result.push(fullPath);
  }
  return result;
}

function sessionStats(root) {
  const sessions = [];
  for (const file of collectJsonlFiles(root)) {
    try {
      const stat = fs.statSync(file);
      sessions.push({ file, mtimeMs: stat.mtimeMs, size: stat.size });
    } catch {
      // A session may disappear while Claude rotates files. Try again next tick.
    }
  }
  return sessions.sort((a, b) => b.mtimeMs - a.mtimeMs);
}

function newestSession(root) {
  return sessionStats(root)[0] || null;
}

function readTail(file, bytes = 32768) {
  let fd;
  try {
    fd = fs.openSync(file, 'r');
    const size = fs.fstatSync(fd).size;
    const start = Math.max(0, size - bytes);
    const buffer = Buffer.alloc(size - start);
    fs.readSync(fd, buffer, 0, buffer.length, start);
    return buffer.toString('utf8');
  } catch {
    return '';
  } finally {
    if (fd !== undefined) fs.closeSync(fd);
  }
}

function parseTailEvents(text) {
  const events = [];
  for (const line of text.trim().split(/\r?\n/).filter(Boolean)) {
    try { events.push(JSON.parse(line)); } catch { /* ignore incomplete lines */ }
  }
  return events;
}

function eventContent(event) {
  const content = event?.message?.content ?? event?.content;
  return Array.isArray(content) ? content : content ? [content] : [];
}

function extractQuestion(text) {
  const events = parseTailEvents(text);
  for (let index = events.length - 1; index >= 0; index--) {
    const event = events[index];
    const content = eventContent(event);
    for (const item of content) {
      if (!item || typeof item !== 'object' || item.type !== 'tool_use') continue;
      if (String(item.name || '').toLowerCase() !== 'askuserquestion') continue;
      const question = item.input?.questions?.[0]?.question ?? item.input?.question;
      if (typeof question === 'string' && question.trim()) return question.trim();
    }
    // A user reply or tool result after AskUserQuestion means that old question
    // has already been handled and must not be shown again on later writes.
    if (event?.message?.role === 'user' || event?.type === 'user' ||
        content.some(item => item?.type === 'tool_result')) return '';
  }
  return '';
}

function extractLatestAssistantText(text) {
  const events = parseTailEvents(text);
  for (let index = events.length - 1; index >= 0; index--) {
    const event = events[index];
    if (event?.message?.role !== 'assistant' && event?.type !== 'assistant') continue;
    const parts = eventContent(event)
      .filter(item => typeof item === 'string' || item?.type === 'text')
      .map(item => typeof item === 'string' ? item : item.text)
      .filter(Boolean);
    if (parts.length) return parts.join(' ').replace(/\s+/g, ' ').trim();
  }
  return '';
}

function classifyTail(text) {
  const lines = text.trim().split(/\r?\n/).filter(Boolean);
  if (!lines.length) return 'working';

  let event;
  try {
    event = JSON.parse(lines.at(-1));
  } catch {
    return 'working';
  }

  const serialized = JSON.stringify(event).toLowerCase();
  const content = event.message?.content ?? event.content;
  const contentItems = Array.isArray(content) ? content : [content];
  const hasRealError = event.is_error === true ||
    event.message?.is_error === true ||
    event.type === 'error' ||
    /^(error|failed|failure)$/.test(String(event.subtype || '').toLowerCase()) ||
    contentItems.some(item => item && typeof item === 'object' && item.is_error === true);
  if (hasRealError) return 'error';
  if (serialized.includes('tool_result')) return 'celebrate';
  if (serialized.includes('tool_use')) return 'working';
  if (event.type === 'user' || event.message?.role === 'user') return 'thinking';
  return 'working';
}

function detectStatus({ root, now = Date.now(), activeMs = 4000, sleepMs = 90000 }) {
  const sessions = sessionStats(root);
  const session = sessions[0] || null;
  if (!session) return { status: 'sleeping', session: null, question: '', summary: '', agentCount: 0 };

  // Subagents have their own JSONL files. A slightly longer window prevents
  // micro-pets from flickering while an agent waits for a tool result.
  const agentActivityMs = Math.max(15000, activeMs * 3);
  const agentCount = sessions.filter(item => now - item.mtimeMs <= agentActivityMs).length;

  const age = now - session.mtimeMs;
  const tail = readTail(session.file);
  const details = {
    question: extractQuestion(tail),
    summary: extractLatestAssistantText(tail)
  };
  if (age <= activeMs) {
    return { status: classifyTail(tail), session, agentCount, ...details };
  }
  if (age >= sleepMs) return { status: 'sleeping', session, agentCount, ...details };
  return { status: 'idle', session, agentCount, ...details };
}

module.exports = {
  classifyTail,
  collectJsonlFiles,
  detectStatus,
  extractLatestAssistantText,
  extractQuestion,
  newestSession,
  sessionStats
};
