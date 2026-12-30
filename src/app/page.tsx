import styles from './landing.module.css';

export default function Home() {
  return <main className={styles.page}>
    <header className={styles.header}>
      <a className={styles.brand} href="/"><img src="/chatify-192.png" alt="" width="38" height="38"/> Chatify</a>
      <a className={styles.smallLink} href="/cloud">Open workspace</a>
    </header>
    <section className={styles.hero}>
      <span className={styles.eyebrow}>CHATIFY WORKSPACE</span>
      <h1>Group conversations.<br/><span>Shared progress.</span></h1>
      <p>Bring your group chats, tasks, files and decisions together in one workspace.</p>
      <a className={styles.cta} href="/cloud">Open Chatify <span aria-hidden="true">→</span></a>
      <small>Works in your browser on phone, tablet and computer.</small>
    </section>
    <section className={styles.features} aria-label="Workspace features">
      <article><h2>Group chat</h2><p>Keep conversations organized by project.</p></article>
      <article><h2>Tasks and decisions</h2><p>Turn discussions into tasks and save important decisions.</p></article>
      <article><h2>Shared files</h2><p>Keep project files together with the group.</p></article>
    </section>
    <footer className={styles.footer}>Chatify · Group workspace</footer>
  </main>;
}
