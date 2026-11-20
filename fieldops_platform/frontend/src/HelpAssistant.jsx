import React, { useEffect, useRef, useState } from 'react';
import { answerHelpQuestion } from './helpAssistant.js';
import './HelpAssistant.css';

const workspaceWelcome = {
  id: 'welcome',
  role: 'assistant',
  text: 'Hi! I’m the CMRG Assistant. Ask me about questionnaires, field assignments, offline collection, quality checks or exports.',
};

const publicWelcome = {
  id: 'welcome',
  role: 'assistant',
  text: 'Welcome to CMRG Data Collect. I can explain how projects move from questionnaire design to field collection, review and export. Ask about a feature or choose a question below.',
};

const workspaceSuggestions = [
  'How do I assign a questionnaire?',
  'How does offline sync work?',
  'How do I review interview audio?',
];

const publicSuggestions = [
  'How does the platform work?',
  'What can an enumerator do?',
  'How do GPS checks work?',
];

export default function HelpAssistant({ context = 'workspace' }) {
  const welcomeMessage = context === 'welcome' ? publicWelcome : workspaceWelcome;
  const suggestions = context === 'welcome' ? publicSuggestions : workspaceSuggestions;
  const [open, setOpen] = useState(false);
  const [draft, setDraft] = useState('');
  const [messages, setMessages] = useState([welcomeMessage]);
  const feedRef = useRef(null);
  const messageSequence = useRef(0);

  useEffect(() => {
    if (open && feedRef.current) {
      feedRef.current.scrollTop = feedRef.current.scrollHeight;
    }
  }, [open, messages]);

  const send = (value) => {
    const text = value.trim();
    if (!text) return;
    const messageId = () => `message-${Date.now()}-${messageSequence.current++}`;

    setMessages((current) => [
      ...current,
      { id: messageId(), role: 'user', text },
      { id: messageId(), role: 'assistant', text: answerHelpQuestion(text) },
    ]);
    setDraft('');
  };

  const reset = () => {
    setMessages([welcomeMessage]);
    setDraft('');
  };

  return (
    <aside className="cmrg-assistant" aria-label="CMRG Assistant">
      {open && (
        <section
          className="cmrg-assistant__panel"
          role="dialog"
          aria-label="Chat with the CMRG Assistant"
        >
          <header className="cmrg-assistant__header">
            <div className="cmrg-assistant__identity">
              <span className="cmrg-assistant__mark" aria-hidden="true">C</span>
              <span>
                <strong>CMRG Assistant</strong>
                <small>{context === 'welcome' ? 'Platform guide · stays in this browser' : 'In-app help · stays on this device'}</small>
              </span>
            </div>
            <div className="cmrg-assistant__controls">
              <button type="button" onClick={reset} aria-label="Clear conversation" title="Clear conversation">↻</button>
              <button type="button" onClick={() => setOpen(false)} aria-label="Close assistant" title="Close">×</button>
            </div>
          </header>

          <div className="cmrg-assistant__messages" ref={feedRef} role="log" aria-live="polite">
            {messages.map((message) => (
              <article
                className={`cmrg-assistant__message cmrg-assistant__message--${message.role}`}
                key={message.id}
              >
                {message.role === 'assistant' && (
                  <span className="cmrg-assistant__avatar" aria-hidden="true">C</span>
                )}
                <p>{message.text}</p>
              </article>
            ))}
            {messages.length === 1 && (
              <div className="cmrg-assistant__suggestions" aria-label="Suggested questions">
                {suggestions.map((suggestion) => (
                  <button type="button" key={suggestion} onClick={() => send(suggestion)}>
                    {suggestion}
                  </button>
                ))}
              </div>
            )}
          </div>

          <p className="cmrg-assistant__privacy">
            Replies use built-in help notes, not a generative AI model. Prompts stay in this browser; don’t enter respondent or account data here.
          </p>
          <form
            className="cmrg-assistant__composer"
            onSubmit={(event) => {
              event.preventDefault();
              send(draft);
            }}
          >
            <label className="cmrg-assistant__sr-only" htmlFor="cmrg-assistant-question">
              Ask the CMRG Assistant
            </label>
            <input
              id="cmrg-assistant-question"
              autoComplete="off"
              maxLength={1000}
              placeholder="Ask a question..."
              value={draft}
              onChange={(event) => setDraft(event.target.value)}
            />
            <button type="submit" disabled={!draft.trim()} aria-label="Send question">➤</button>
          </form>
        </section>
      )}
      <button
        className="cmrg-assistant__launcher"
        type="button"
        aria-expanded={open}
        onClick={() => setOpen((current) => !current)}
      >
        <span aria-hidden="true">✦</span>
        {open ? 'Close assistant' : 'Ask CMRG Assistant'}
      </button>
    </aside>
  );
}
