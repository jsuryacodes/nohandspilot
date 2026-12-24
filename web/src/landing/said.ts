// Every command the landing page shows, in one place, so a test can check that the real Brain does each one.

/** What the hero plays once, until you take over. */
export const SHOW = [
  'can you open Chrome, new tab, and search for Docker networking',
  'play lofi beats on YouTube',
  'show numbers',
  'click 3',
  'pause the video',
];

/** The sentences you can take apart in "From your mouth to your Mac". Each has a measured voice line. */
export const JOURNEYS = [
  'can you open Chrome, new tab, and search for Docker networking',
  'could you please open the terminal in VS Code',
  'study mode',
  'click on the send button',
];

/** One it doesn't know, for the safety section. */
export const UNKNOWN = 'open Chrome, blorp the thing, new tab';

export const TEACH = 'when I say focus time, do open Notion, mute';
export const TAUGHT = 'focus time';
