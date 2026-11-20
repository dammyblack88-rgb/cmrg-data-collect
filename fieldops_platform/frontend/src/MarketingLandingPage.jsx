import React from 'react';
import './MarketingLandingPage.css';

const workflow = [
  ['01', 'Build', 'Design a questionnaire with the questions and checks your study needs.'],
  ['02', 'Assign', 'Issue approved questionnaires to the right field team.'],
  ['03', 'Collect', 'Interview respondents online or when the network is unavailable.'],
  ['04', 'Sync', 'Send saved interviews when a connection returns.'],
  ['05', 'Verify', 'Review submissions, location details and quality flags.'],
  ['06', 'Export', 'Download collected data for research and analysis.'],
];

const capabilities = [
  ['Questionnaire studio', 'Build common surveys visually or bring an existing XLSForm into your workflow.'],
  ['Field collection', 'Give enumerators their assigned questionnaires and a clear way to save interview progress.'],
  ['Field supervision', 'Review incoming work, quality flags and location reports in one workspace.'],
  ['Research exports', 'Review and export submitted responses for your analysis process.'],
];

const departments = [
  [
    '01',
    'Executive Leadership & Strategy',
    'Guiding market and social research excellence across Nigeria and West Africa.',
    'RC378525',
  ],
  [
    '02',
    'Quantitative & Qualitative Research Division',
    'End-to-end survey design, consumer insights, health, NGO, and youth marketing studies.',
  ],
  [
    '03',
    'Field Operations & National Enumerator Network',
    'Nationwide field execution across all 36 States + FCT with real-time GPS verification and geofencing.',
  ],
  [
    '04',
    'Data Processing, Quality Control & Analytics',
    'Real-time validation, audio/evidence auditing, statistical modeling, and executive reporting.',
  ],
];

export default function MarketingLandingPage({ onLogin, onTry, onCreate }) {
  return (
    <div className="marketing-site">
      <header className="site-header">
        <a className="site-brand" href="#top" aria-label="CMRG Data Collect home">
          <span className="brand-mark" aria-hidden="true">C</span>
          <span>
            <strong>CMRG <em>DATA COLLECT</em></strong>
            <small>REAL PEOPLE · REAL DATA</small>
          </span>
        </a>
        <nav className="site-nav" aria-label="Main navigation">
          <a href="#workflow">How it works</a>
          <a href="#platform">Platform</a>
          <a href="#departments">Our departments</a>
        </nav>
        <div className="site-actions">
          <button className="site-login" onClick={onLogin}>Sign in</button>
          <button className="site-console" onClick={onCreate}>Open console <span aria-hidden="true">↗</span></button>
        </div>
      </header>

      <main>
        <section className="site-hero" id="top" aria-labelledby="hero-title">
          <img
            className="site-hero-image"
            src="/market-interview.jpg"
            alt=""
          />
          <div className="site-hero-shade" />
          <div className="site-hero-content">
            <p className="site-eyebrow">COMMUNICATION &amp; MARKETING RESEARCH GROUP</p>
            <h1 id="hero-title">Real people.<br />Real data.<br /><span>Real insights.</span></h1>
            <p className="site-hero-description">
              Take every questionnaire from the research desk to the street and back.
              Interview respondents, support field teams and bring collected data
              together—even when the signal drops.
            </p>
            <div className="site-hero-actions">
              <button className="site-primary" onClick={onCreate}>Build a questionnaire <span aria-hidden="true">→</span></button>
              <button className="site-secondary" onClick={onTry}><span aria-hidden="true">▯</span> Try the field app</button>
            </div>
          </div>
          <span className="site-hero-caption">FIELD RESEARCH, CONNECTED.</span>
        </section>

        <section className="workflow-section" id="workflow" aria-labelledby="workflow-title">
          <div className="section-heading">
            <div>
              <p className="site-eyebrow">THE FIELDWORK LOOP</p>
              <h2 id="workflow-title">From the research desk<br />to the field and back again.</h2>
            </div>
            <p>One connected workflow for the people who plan, collect and review research.</p>
          </div>
          <ol className="workflow-grid">
            {workflow.map(([number, title, description]) => (
              <li key={number}>
                <span className="workflow-number">{number}</span>
                <h3>{title}</h3>
                <p>{description}</p>
              </li>
            ))}
          </ol>
        </section>

        <section className="platform-section" id="platform" aria-labelledby="platform-title">
          <div className="section-heading">
            <div>
              <p className="site-eyebrow">A PRACTICAL RESEARCH WORKSPACE</p>
              <h2 id="platform-title">Every team. One clear view.</h2>
            </div>
            <p>Plan the study, prepare the field team and keep the work moving.</p>
          </div>
          <div className="capability-grid">
            {capabilities.map(([title, description], index) => (
              <article className="capability-card" key={title}>
                <span className="capability-number">0{index + 1}</span>
                <h3>{title}</h3>
                <p>{description}</p>
              </article>
            ))}
          </div>
        </section>

        <section className="departments-section" id="departments" aria-labelledby="departments-title">
          <div className="section-heading">
            <div>
              <p className="site-eyebrow">CMRG LTD.</p>
              <h2 id="departments-title">Four teams. One research mission.</h2>
            </div>
            <p>Research, field operations and data quality working together across Nigeria and West Africa.</p>
          </div>
          <div className="department-grid">
            {departments.map(([number, title, description, registration]) => (
              <article className="department-card" key={number}>
                <span className="department-number">{number}</span>
                <h3>{title}</h3>
                <p>{description}</p>
                {registration && (
                  <small className="department-registration">Company registration · {registration}</small>
                )}
              </article>
            ))}
          </div>
        </section>

        <section className="research-cta" id="research-teams" aria-labelledby="research-title">
          <div>
            <p className="site-eyebrow">BUILT AROUND FIELDWORK</p>
            <h2 id="research-title">Good research starts<br />with a connected team.</h2>
            <p>Bring your projects, questionnaires and fieldwork into one CMRG workspace.</p>
          </div>
          <button className="site-primary" onClick={onCreate}>Open the console <span aria-hidden="true">→</span></button>
        </section>
      </main>

      <footer className="site-footer">
        <a className="site-brand" href="#top" aria-label="Back to CMRG Data Collect home">
          <span className="brand-mark" aria-hidden="true">C</span>
          <span><strong>CMRG <em>DATA COLLECT</em></strong><small>REAL PEOPLE · REAL DATA</small></span>
        </a>
        <span>Communication &amp; Marketing Research Group</span>
      </footer>
    </div>
  );
}
