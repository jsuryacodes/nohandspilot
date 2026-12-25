// Your microphone on the website: the browser's own speech recognition for the words, and the loudness for the line.
import { useCallback, useEffect, useRef, useState } from 'react';

// The Web Speech API, as much of it as this uses (Chrome and Safari prefix it)
interface Recognition {
  lang: string;
  continuous: boolean;
  interimResults: boolean;
  onresult:
    | ((e: {
        results: ArrayLike<ArrayLike<{ transcript: string }> & { isFinal: boolean }>;
      }) => void)
    | null;
  onerror: ((e: { error: string }) => void) | null;
  onend: (() => void) | null;
  start(): void;
  stop(): void;
}
const speech = globalThis as unknown as {
  SpeechRecognition?: new () => Recognition;
  webkitSpeechRecognition?: new () => Recognition;
};
const Recognizer = speech.SpeechRecognition ?? speech.webkitSpeechRecognition;

/** The quiet that ends a command, like Pilot's own (WakeWord.quietAfterCommand). */
const QUIET = 1200;
const WHY: Record<string, string> = {
  'not-allowed': 'The microphone is blocked for this page. Type it instead.',
  'no-speech': "Didn't hear anything.",
};

/** `onWords`: what's been heard so far, as it changes. `onDone`: you went quiet, so this is the command. */
export function useMic(onWords: (text: string) => void, onDone: (text: string) => void) {
  const [on, setOn] = useState(false);
  const [problem, setProblem] = useState('');
  const level = useRef<number[]>([]); // loudness, 0 to 1, 20 a second
  const stop = useRef(() => {});
  const latest = useRef({ onWords, onDone });
  useEffect(() => {
    latest.current = { onWords, onDone };
  });
  useEffect(() => () => stop.current(), []);

  const start = useCallback(() => {
    if (!Recognizer) {
      setProblem('This browser has no speech recognition. Type it, or dictate with Wispr Flow.');
      return;
    }
    const r = new Recognizer();
    let text = '';
    let quiet = 0;
    let over = false;
    level.current = [];
    const closeMic = listen(level.current);
    const finish = () => {
      if (over) return;
      over = true;
      window.clearTimeout(quiet);
      closeMic();
      r.stop();
      setOn(false);
      if (text) latest.current.onDone(text);
    };
    r.lang = navigator.language || 'en-US';
    r.continuous = true;
    r.interimResults = true;
    r.onresult = (e) => {
      // each pause ends a result, so pauses become the commas a chain is split on
      text = Array.from(e.results, (x) => x[0].transcript.trim())
        .filter(Boolean)
        .join(', ');
      latest.current.onWords(text);
      window.clearTimeout(quiet);
      quiet = window.setTimeout(finish, QUIET);
    };
    r.onerror = (e) => {
      if (e.error !== 'aborted') setProblem(WHY[e.error] ?? 'Speech recognition stopped.');
    };
    r.onend = finish;
    stop.current = finish;
    setProblem('');
    setOn(true);
    r.start();
  }, []);

  return { on, problem, level, toggle: () => (on ? stop.current() : start()) };
}

/** Pushes the microphone's loudness into `out` until the returned function is called. */
function listen(out: number[]) {
  let done = false;
  let close = () => {};
  navigator.mediaDevices
    ?.getUserMedia({ audio: true })
    .then((stream) => {
      const audio = new AudioContext();
      const analyser = audio.createAnalyser();
      analyser.fftSize = 1024;
      audio.createMediaStreamSource(stream).connect(analyser);
      const buffer = new Float32Array(analyser.fftSize);
      const timer = window.setInterval(() => {
        analyser.getFloatTimeDomainData(buffer);
        const power = buffer.reduce((sum, v) => sum + v * v, 0) / buffer.length;
        // -55 dB is a quiet room, -15 dB is close to the microphone
        out.push(Math.max(0, Math.min(1, (10 * Math.log10(power + 1e-9) + 55) / 40)));
      }, 50);
      close = () => {
        window.clearInterval(timer);
        stream.getTracks().forEach((t) => t.stop());
        void audio.close();
      };
      if (done) close();
    })
    .catch(() => {}); // the words still come from the recogniser; only the line stays flat
  return () => {
    done = true;
    close();
  };
}
