import type { ReactNode } from 'react';

/** Setting Pilot up on a Mac, for the setup window and the landing page. */
export const SETUP: { title: string; text: ReactNode }[] = [
  {
    title: 'Open it',
    text: (
      <>
        Unzip the latest release and move Pilot to Applications. Apple hasn’t notarized it, so macOS
        stops the first launch: go to System Settings, Privacy &amp; Security, and choose{' '}
        <b>Open Anyway</b>.
      </>
    ),
  },
  {
    title: 'Allow Accessibility',
    text: (
      <>
        That’s how Pilot catches a command and presses keys. Turn Pilot on under Privacy &amp;
        Security, <b>Accessibility</b>.
      </>
    ),
  },
  {
    title: 'Teach Wispr Flow its name',
    text: (
      <>
        In Wispr Flow, open the Dictionary and add <b>Pilot</b>, so it’s never heard as “Pilate”.
      </>
    ),
  },
  {
    title: 'Say something',
    text: (
      <>
        Hold your Wispr key anywhere and say <b>“Pilot, open Finder”</b>.
      </>
    ),
  },
  {
    title: 'Let go of the key, if you like',
    text: (
      <>
        Turn on <b>Listen for “Pilot”</b> in its menu. Pilot listens on your Mac for its name only,
        then starts Wispr Flow, which writes every command. Say “Pilot”, wait for the voice line,
        then the command.
      </>
    ),
  },
];
