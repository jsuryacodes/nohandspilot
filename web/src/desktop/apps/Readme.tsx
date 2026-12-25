import { useEffect, useState, type ReactNode } from 'react';
import { loadFile } from '../files';

/** A repo file's text, once it has loaded. */
export function useFile(name: string) {
  const [text, setText] = useState('');
  useEffect(() => {
    let on = true;
    loadFile(name).then((t) => on && setText(t));
    return () => {
      on = false;
    };
  }, [name]);
  return text;
}

/** This project's README, with just enough Markdown: headings, paragraphs, bullets, code, bold and links. */
export function Readme() {
  const text = useFile('README.md');
  const inline = (s: string) =>
    s.split(/(`[^`]+`|\*\*[^*]+\*\*|\[[^\]]+\]\([^)]+\))/).map((part, i) => {
      if (part.startsWith('`'))
        return (
          <code key={i} className="rounded-[4px] bg-hush px-1 font-code text-[13px]">
            {part.slice(1, -1)}
          </code>
        );
      if (part.startsWith('**')) return <strong key={i}>{part.slice(2, -2)}</strong>;
      if (part.startsWith('['))
        return (
          <span key={i} className="underline">
            {part.slice(1, part.indexOf(']'))}
          </span>
        );
      return part;
    });
  const blocks: ReactNode[] = [];
  const lines = text.split('\n');
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (line.startsWith('```')) {
      const code: string[] = [];
      while (++i < lines.length && !lines[i].startsWith('```')) code.push(lines[i]);
      blocks.push(
        <pre key={i} className="overflow-x-auto rounded-field bg-hush p-3 font-code text-[12px]">
          {code.join('\n')}
        </pre>,
      );
    } else if (line.startsWith('#')) {
      const level = line.indexOf(' ');
      blocks.push(
        <p key={i} className={level === 1 ? 'loud text-[26px]' : 'mt-2 text-[18px] font-bold'}>
          {line.slice(level + 1)}
        </p>,
      );
    } else if (/^(- |\d+\. )/.test(line)) {
      const item = [line.replace(/^(- |\d+\. )/, '')];
      while (i + 1 < lines.length && /^ {2,}\S/.test(lines[i + 1])) item.push(lines[++i].trim());
      blocks.push(
        <p key={i} className="pl-4 -indent-3">
          • {inline(item.join(' '))}
        </p>,
      );
    } else if (line.trim() && !/^[<|!]/.test(line)) {
      const para = [line];
      while (i + 1 < lines.length && lines[i + 1].trim() && !/^(#|- |```|[<|!])/.test(lines[i + 1]))
        para.push(lines[++i]);
      blocks.push(<p key={i}>{inline(para.join(' '))}</p>);
    }
  }
  return <div className="space-y-3">{blocks}</div>;
}
