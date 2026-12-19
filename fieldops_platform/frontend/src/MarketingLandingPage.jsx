import React, { useEffect, useState } from 'react';
import BackgroundVideo from './BackgroundVideo.jsx';
import CmrgBrandLogo from './CmrgBrandLogo.jsx';
import HelpAssistant from './HelpAssistant.jsx';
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
  ['Questionnaire authoring', 'Build forms visually, import supported spreadsheet instruments, validate rules and publish reviewed versions.'],
  ['Offline field collection', 'Keep assigned forms, drafts and queued submissions in the mobile app’s encrypted local store.'],
  ['Team operations', 'Invite staff with roles, organize project teams and assign questionnaires with targets and deadlines.'],
  ['Quality and supervision', 'Review submissions, GPS evidence, media and explainable quality flags. Location alone is not proof of identity or presence.'],
  ['Analysis and exports', 'Explore aggregate charts and prepare CSV, Excel, PDF and geographic outputs for research teams.'],
  ['Finance controls', 'Prepare approved-submission payout batches with separate administrator approval and bank-instruction exports. No live transfer is initiated.'],
];

const researchServices = [
  ['Ad hoc studies', 'Focused, one-time research designed around a specific CMRG client question.'],
  ['Advertising research', 'Creative, campaign and media testing that turns audience response into practical decisions.'],
  ['Brand health tracker', 'Repeatable tracking of awareness, consideration, preference and brand performance.'],
  ['Customer intercept surveys', 'Immediate feedback at stores, events, service points or relevant customer moments.'],
  ['Customer satisfaction surveys', 'Understand satisfaction, friction, loyalty and the actions that improve customer experience.'],
  ['Usage, habits & attitude', 'Explore product usage, routines, motivations and attitudes across consumer segments.'],
  ['Distribution checks', 'Verify product availability, display compliance, pricing and outlet coverage in the field.'],
  ['Full-mix product testing', 'Test names, concepts, packaging, product attributes and related propositions with consumers.'],
  ['Opinion poll studies', 'Measure public or stakeholder opinion with transparent sampling, quality and reporting controls.'],
];

const departments = [
  [
    '01',
    'Executive Leadership & Strategy',
    'Guiding market and social research excellence across Nigeria and West Africa.',
    'RC37852',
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

const videoStories = [
  { id: 'brand', title: 'CMRG brand story', description: 'A quick introduction to the CMRG research platform.' },
  { id: 'gps', title: 'GPS verification', description: 'See how location evidence supports field quality review.' },
  { id: 'situation-room', title: 'Situation Room', description: 'Follow project activity and incoming fieldwork.' },
  { id: 'offline-sync', title: 'Offline-first collection', description: 'Keep interviews moving when the network drops.' },
  { id: 'security', title: 'Secure data workflow', description: 'See the safeguards around field data and review.' },
  { id: 'virtual-watch', title: 'Virtual Watch', description: 'Monitor authorized field operations at a glance.' },
  { id: 'coverage', title: 'National coverage', description: 'Explore the reach of CMRG field operations.' },
];

export default function MarketingLandingPage({ onLogin, onTry, onCreate }) {
  const [activeVideo, setActiveVideo] = useState(null);

  return (
    <div className="marketing-site">
      <header className="site-header">
        <a className="site-brand" href="#top" aria-label="CMRG Data Collect home">
          <CmrgBrandLogo compact />
          <span>
            <strong>CMRG <em>DATA COLLECT</em></strong>
            <small>REAL PEOPLE · REAL DATA</small>
          </span>
        </a>
        <nav className="site-nav" aria-label="Main navigation">
          <a href="#workflow">How it works</a>
          <a href="#platform">Platform</a>
          <a href="#services">Services</a>
          <a href="#video-stories">Watch CMRG</a>
          <a href="#departments">Our departments</a>
          <a href="#ownership">Ownership</a>
        </nav>
        <div className="site-actions">
          <button className="site-login" onClick={onLogin}>Sign in</button>
          <button className="site-console" onClick={onCreate}>Open console <span aria-hidden="true">↗</span></button>
        </div>
      </header>

      <main>
        <section className="site-hero" id="top" aria-labelledby="hero-title">
          <BackgroundVideo
            videoId="welcome"
            poster="/market-interview.jpg"
            className="site-hero-video"
            delayMs={1000}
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

        <section className="services-section" id="services" aria-labelledby="services-title">
          <div className="section-heading">
            <div>
              <p className="site-eyebrow">CMRG RESEARCH SERVICES</p>
              <h2 id="services-title">One platform for the full<br />scope of CMRG research.</h2>
            </div>
            <p>Configure each project for the method CMRG needs, then use the same field, evidence and reporting workflow.</p>
          </div>
          <div className="services-grid">
            {researchServices.map(([title, description]) => (
              <article className="service-card" key={title}>
                <h3>{title}</h3>
                <p>{description}</p>
              </article>
            ))}
          </div>
        </section>

        <section className="ownership-section" id="ownership" aria-labelledby="ownership-title">
          <div className="ownership-copy">
            <p className="site-eyebrow">BUILT FOR CMRG</p>
            <h2 id="ownership-title">CMRG controls the platform and its operating accounts.</h2>
            <p>
              There are no per-user or per-submission software licence fees and no
              renewal requirement to keep using the application. CMRG owns and pays
              its hosting, database, storage, domain, backups and any approved
              third-party services directly. Actual provider charges depend on
              usage and must be confirmed before purchase.
            </p>
          </div>
          <div className="ownership-note">
            <strong>No software subscription</strong>
            <span>Infrastructure and optional external services are separate operating costs—not represented as free.</span>
          </div>
        </section>

        <section className="video-stories" id="video-stories" aria-labelledby="video-stories-title">
          <div className="section-heading">
            <div>
              <p className="site-eyebrow">CMRG IN THE FIELD</p>
              <h2 id="video-stories-title">See the work in motion.</h2>
            </div>
            <p>Choose a short feature film. The selected clip streams on demand and pauses outside the viewport.</p>
          </div>
          <div className="video-stories__layout">
            <div className="video-stories__stage">
              {activeVideo ? (
                <BackgroundVideo
                  key={activeVideo.id}
                  videoId={activeVideo.id}
                  poster="/market-interview.jpg"
                  className="video-stories__background"
                  delayMs={0}
                />
              ) : (
                <div className="video-stories__placeholder" />
              )}
              <div className="video-stories__stage-copy">
                <span>{activeVideo ? 'NOW PLAYING · MUTED' : 'SHORT FILMS · STREAM ON DEMAND'}</span>
                <h3>{activeVideo?.title || 'Fieldwork, connected.'}</h3>
                <p>{activeVideo?.description || 'Select a story to see how CMRG supports research teams from planning through review.'}</p>
              </div>
            </div>
            <div className="video-stories__choices" aria-label="Choose a CMRG video">
              {videoStories.map((story) => (
                <button
                  type="button"
                  key={story.id}
                  className={activeVideo?.id === story.id ? 'is-selected' : ''}
                  aria-pressed={activeVideo?.id === story.id}
                  onClick={() => setActiveVideo(story)}
                >
                  <span>{story.title}</span>
                  <small>{story.description}</small>
                </button>
              ))}
            </div>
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
          <CmrgBrandLogo compact />
          <span><strong>CMRG <em>DATA COLLECT</em></strong><small>REAL PEOPLE · REAL DATA</small></span>
        </a>
        <address className="site-footer-contact">
          <span>Communication &amp; Marketing Research Group</span>
          <a href="mailto:info@cmrgltd.com">info@cmrgltd.com</a>
          <a href="tel:+2349060640278">+234 (0) 906 064 0278</a>
          <a href="https://maps.app.goo.gl/VwT8V55DdL5ttr1v5" target="_blank" rel="noreferrer">
            24 Eric Moore Street, Wemabod Estate, Off Ajao Road, Ikeja
          </a>
        </address>
        <div className="site-footer-credit">
          <span>IDEA, DESIGN &amp; BUILD</span>
          <strong>Afolabi Oluwadamilare Simeon &amp; Team</strong>
          <small>CEO of SimeonJRStudios</small>
        </div>
      </footer>
      <HelpAssistant context="welcome" />
    </div>
  );
}
