'use strict';

const vscode = require('vscode');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawn } = require('child_process');
const { detectStatus } = require('./status-detector');

let overlayProcess;
let pollTimer;
let actionTimer;
let restartTimer;
let statusFile;
let actionFile;
let manualStatus = null;
let lastStatus = '';
let lastCelebrateAt = 0;
let previousDetectedStatus = '';
let lastQuestionKey = '';
let activeNotification = null;
let agentCount = 1;

function config() {
  const c = vscode.workspace.getConfiguration('claudePet');
  return {
    enabled: c.get('enabled', true),
    alwaysOnTop: c.get('alwaysOnTop', true),
    scale: c.get('scale', 1),
    animationSpeed: c.get('animationSpeed', 1),
    wallWalking: c.get('wallWalking', false),
    hideAtEdgeWhenIdle: c.get('hideAtEdgeWhenIdle', false),
    dialogClickAction: c.get('dialogClickAction', 'externalTerminal'),
    dialogFontScale: c.get('dialogFontScale', 1.35),
    color: c.get('color', '#DA7756'),
    idleToSleepSeconds: c.get('idleToSleepSeconds', 90),
    activityWindowSeconds: c.get('activityWindowSeconds', 4),
    claudeDataPath: c.get('claudeDataPath', '')
  };
}

function atomicWriteJson(file, value) {
  const temp = `${file}.tmp`;
  fs.writeFileSync(temp, JSON.stringify(value), 'utf8');
  fs.renameSync(temp, file);
}

function publish(status, message = '') {
  if (!statusFile) return;
  const c = config();
  const payload = {
    status,
    message,
    color: c.color,
    scale: c.scale,
    animationSpeed: c.animationSpeed,
    wallWalking: c.wallWalking,
    hideAtEdgeWhenIdle: c.hideAtEdgeWhenIdle,
    dialogClickAction: c.dialogClickAction,
    dialogFontScale: c.dialogFontScale,
    agentCount,
    alwaysOnTop: c.alwaysOnTop,
    notification: activeNotification,
    workspaceName: vscode.workspace.name || '',
    updatedAt: Date.now()
  };
  try {
    atomicWriteJson(statusFile, payload);
    lastStatus = status;
  } catch (error) {
    console.error('[Claude Pet] Could not update status:', error);
  }
}

function claudeRoot() {
  const configured = config().claudeDataPath.trim();
  if (configured) return configured.replace(/^~(?=$|[\\/])/, os.homedir());
  return path.join(os.homedir(), '.claude', 'projects');
}

function pollClaude() {
  if (manualStatus) {
    if (lastStatus !== manualStatus) publish(manualStatus, 'manual');
    return;
  }

  const c = config();
  const detected = detectStatus({
    root: claudeRoot(),
    activeMs: c.activityWindowSeconds * 1000,
    sleepMs: c.idleToSleepSeconds * 1000
  });
  const previousAgentCount = agentCount;
  agentCount = Math.max(1, detected.agentCount || 1);

  const sessionKey = detected.session ? `${detected.session.file}:${detected.session.mtimeMs}` : '';
  if (detected.question && sessionKey && sessionKey !== lastQuestionKey &&
      !['idle', 'sleeping'].includes(detected.status)) {
    lastQuestionKey = sessionKey;
    showNotification('question', detected.question, detected.session.file);
  }

  const wasActive = ['working', 'thinking', 'celebrate', 'error'].includes(previousDetectedStatus);
  if (detected.status === 'idle' && wasActive && detected.summary) {
    showNotification('complete', detected.summary, detected.session.file);
  }
  previousDetectedStatus = detected.status;

  let next = detected.status;
  // Tool results are momentary; keep the happy animation readable for a moment.
  if (next === 'celebrate') lastCelebrateAt = Date.now();
  if (Date.now() - lastCelebrateAt < 2400 && next !== 'error') next = 'celebrate';
  if (next !== lastStatus || agentCount !== previousAgentCount) {
    publish(next, detected.session ? path.basename(detected.session.file) : 'waiting for Claude');
  }
}

function shorten(text, limit = 40) {
  const clean = String(text || '').replace(/\s+/g, ' ').trim();
  return clean.length <= limit ? clean : `${clean.slice(0, limit - 1).trimEnd()}…`;
}

function showNotification(kind, text, session = '') {
  if (kind === 'complete') lastCelebrateAt = Date.now();
  activeNotification = {
    id: `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
    kind,
    title: kind === 'question' ? 'Claude задаёт вопрос' : 'Задача завершена',
    text: shorten(text, 40),
    session
  };
  publish(kind === 'question' ? 'thinking' : 'celebrate', 'notification');
}

async function focusClaudeTerminal() {
  const terminals = vscode.window.terminals;
  const active = vscode.window.activeTerminal;
  const terminal = active && /claude/i.test(active.name)
    ? active
    : terminals.find(item => /claude/i.test(item.name));
  if (terminal) terminal.show(false);
  else await vscode.commands.executeCommand('workbench.action.terminal.focus');
}

function pollActions() {
  if (!actionFile || !fs.existsSync(actionFile)) return;
  try {
    const action = JSON.parse(fs.readFileSync(actionFile, 'utf8'));
    fs.unlinkSync(actionFile);
    if (action.type === 'openClaude') {
      activeNotification = null;
      publish(lastStatus || 'idle', 'notification opened');
      void focusClaudeTerminal();
    } else if (action.type === 'openSettings') {
      void vscode.commands.executeCommand('workbench.action.openSettings', 'claudePet');
    } else if (action.type === 'dismiss') {
      activeNotification = null;
      publish(lastStatus || 'idle', 'notification dismissed');
    }
  } catch {
    // The overlay may still be replacing the action file. Retry next tick.
  }
}

function startPolling() {
  clearInterval(pollTimer);
  clearInterval(actionTimer);
  clearTimeout(restartTimer);
  pollClaude();
  pollTimer = setInterval(pollClaude, 1000);
  actionTimer = setInterval(pollActions, 250);
}

function stopOverlay() {
  clearInterval(pollTimer);
  clearInterval(actionTimer);
  pollTimer = undefined;
  actionTimer = undefined;
  restartTimer = undefined;
  if (overlayProcess && !overlayProcess.killed) overlayProcess.kill();
  overlayProcess = undefined;
  if (statusFile) {
    try { fs.unlinkSync(statusFile); } catch { /* already gone */ }
  }
  if (actionFile) {
    try { fs.unlinkSync(actionFile); } catch { /* already gone */ }
  }
}

function startOverlay(context) {
  if (process.platform !== 'win32') {
    vscode.window.showWarningMessage('Claude Pet desktop overlay currently supports Windows only.');
    return;
  }
  if (overlayProcess && !overlayProcess.killed) return;

  fs.mkdirSync(context.globalStorageUri.fsPath, { recursive: true });
  statusFile = path.join(context.globalStorageUri.fsPath, `status-${process.pid}.json`);
  actionFile = path.join(context.globalStorageUri.fsPath, `action-${process.pid}.json`);
  publish('idle', 'starting');

  const script = path.join(context.extensionPath, 'desktop', 'ClaudePet.ps1');
  overlayProcess = spawn('powershell.exe', [
    '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass',
    '-WindowStyle', 'Hidden', '-File', script,
    '-StatusFile', statusFile, '-ActionFile', actionFile,
    '-ParentPid', String(process.pid)
  ], { windowsHide: true, stdio: 'ignore' });
  overlayProcess.on('error', error => {
    vscode.window.showErrorMessage(`Claude Pet could not start: ${error.message}`);
  });
  overlayProcess.on('exit', code => {
    overlayProcess = undefined;
    // A second VS Code window exits with code 17 when another pet owns the
    // singleton. Retry occasionally so it can take over if that owner closes.
    if (code === 17 && config().enabled) {
      clearTimeout(restartTimer);
      restartTimer = setTimeout(() => startOverlay(context), 7000 + Math.random() * 3000);
    }
  });
  startPolling();
}

function activate(context) {
  const setManual = status => {
    manualStatus = status;
    publish(status, 'manual');
    startOverlay(context);
  };

  context.subscriptions.push(
    vscode.commands.registerCommand('claudePet.show', () => startOverlay(context)),
    vscode.commands.registerCommand('claudePet.hide', stopOverlay),
    vscode.commands.registerCommand('claudePet.auto', () => {
      manualStatus = null;
      startOverlay(context);
      pollClaude();
      vscode.window.setStatusBarMessage('$(hubot) Claude Pet: automatic status', 2500);
    }),
    vscode.commands.registerCommand('claudePet.working', () => setManual('working')),
    vscode.commands.registerCommand('claudePet.thinking', () => setManual('thinking')),
    vscode.commands.registerCommand('claudePet.sleeping', () => setManual('sleeping')),
    vscode.commands.registerCommand('claudePet.celebrate', () => setManual('celebrate')),
    vscode.commands.registerCommand('claudePet.testNotification', () => {
      startOverlay(context);
      showNotification('complete', 'Задача успешно завершена — нажмите, чтобы открыть Claude');
    }),
    vscode.commands.registerCommand('claudePet.configure', () =>
      vscode.commands.executeCommand('workbench.action.openSettings', 'claudePet')),
    vscode.workspace.onDidChangeConfiguration(event => {
      if (event.affectsConfiguration('claudePet')) {
        if (config().enabled) {
          startOverlay(context);
          publish(lastStatus || 'idle', 'settings changed');
        } else stopOverlay();
      }
    }),
    { dispose: stopOverlay }
  );

  if (config().enabled) startOverlay(context);
}

function deactivate() {
  stopOverlay();
}

module.exports = { activate, deactivate };
