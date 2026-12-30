'use client';

import { useEffect, useRef } from 'react';
import type { CSSProperties } from 'react';
import styles from './landing.module.css';

const headline = 'Good conversations move the work forward.';

export default function LandingExperience() {
  const pageRef = useRef<HTMLElement>(null);

  useEffect(() => {
    const page = pageRef.current;
    if (!page) return;
    let frame = 0;
    const updateDaylight = () => {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        const maxScroll = document.documentElement.scrollHeight - window.innerHeight;
        const progress = maxScroll > 0 ? Math.min(1, window.scrollY / maxScroll) : 1;
        page.style.setProperty('--daylight', String(progress));
      });
    };
    updateDaylight();
    window.addEventListener('scroll', updateDaylight, { passive: true });
    window.addEventListener('resize', updateDaylight);
    return () => {
      cancelAnimationFrame(frame);
      window.removeEventListener('scroll', updateDaylight);
      window.removeEventListener('resize', updateDaylight);
    };
  }, []);

  return (
    <main ref={pageRef} className={styles.page}>
      <header className={styles.header}>
        <a className={styles.brand} href="/" aria-label="Chatify home">
          <span className={styles.brandMark} aria-hidden="true">c</span>chatify
        </a>
        <span className={styles.headerNote}>A workspace for the work behind the chat</span>
      </header>

      <section className={styles.hero} aria-labelledby="landing-title">
        <div className={styles.heroCopy}>
          <span className={styles.eyebrow}>CHATIFY · PROJECT WORKSPACE</span>
          <h1 id="landing-title" aria-label={headline}>
            <span aria-hidden="true">{headline.split(' ').map((word, wordIndex) => (
              <span className={styles.word} key={`word-${wordIndex}`}>
                {Array.from(word).map((letter, letterIndex) => (
                  <span className={styles.letter} key={`${letter}-${letterIndex}`} style={{ '--letter-index': headline.slice(0, headline.indexOf(word)).length + letterIndex } as CSSProperties}>
                    {letter}
                  </span>
                ))}
              </span>
            ))}</span>
          </h1>
          <p className={styles.intro}>Keep the conversation, decisions, and next steps in one clear place.</p>
          <a className={styles.cta} href="/cloud">Start chatting <span aria-hidden="true">↗</span></a>
        </div>

        <div className={styles.scene} aria-hidden="true">
          <div className={styles.orbit} />
          <div className={`${styles.glassCard} ${styles.cardBack}`}>
            <span className={styles.cardKicker}>PROJECT NOTES</span>
            <div className={styles.noteLine} />
            <div className={`${styles.noteLine} ${styles.noteShort}`} />
            <div className={styles.noteRule} />
            <div className={`${styles.noteLine} ${styles.noteMid}`} />
          </div>
          <div className={`${styles.glassCard} ${styles.cardFront}`}>
            <div className={styles.cardTop}><span className={styles.cardDot} /> studio / general <span className={styles.cardTime}>TODAY</span></div>
            <div className={styles.sampleMessage}><span className={styles.sampleAvatar}>A</span><div><b>Alex</b><p>Let’s keep the plan simple and clear.</p></div></div>
            <div className={`${styles.sampleMessage} ${styles.sampleReply}`}><span className={styles.sampleAvatar}>Y</span><div><b>You</b><p>I’ve added the next steps.</p></div></div>
            <div className={styles.cardComposer}><span>Write a message…</span><span className={styles.sendGlyph}>↗</span></div>
          </div>
          <div className={`${styles.glassCard} ${styles.cardFloat}`}>
            <span className={styles.floatGlyph}>✓</span><span>Next step, captured.</span>
          </div>
        </div>
        <div className={styles.scrollCue}><span /> Scroll to see the day arrive</div>
      </section>

      <section className={styles.daybreak} aria-label="Chatify workspace details">
        <div className={styles.daybreakInner}>
          <span className={styles.eyebrow}>A LITTLE LESS SCATTERED</span>
          <div className={styles.featureGrid}>
            <article><span>01</span><h2>Talk it through.</h2><p>Give every project a conversation with room to think.</p></article>
            <article><span>02</span><h2>Keep the decision.</h2><p>Make the direction easy to find when the chat moves on.</p></article>
            <article><span>03</span><h2>Know what’s next.</h2><p>Turn plans into shared tasks your team can follow.</p></article>
          </div>
          <footer className={styles.footer}><span>chatify</span><span>Made for the work you do together.</span></footer>
        </div>
      </section>
    </main>
  );
}
