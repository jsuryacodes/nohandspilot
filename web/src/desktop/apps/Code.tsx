import { Glyph, Icon } from '../draw';
import { FILE_NAMES } from '../files';
import type { Win } from '../sim';
import { useScrollTo } from '../Window';
import { Caret, chosen, Hit, row, Title, type Ctx } from './kit';
import { useFile } from './Readme';

const W: Win = 'Visual Studio Code';

/** Weight does what colour usually does: strings heavy, comments light. */
function Line({ line }: { line: string }) {
  return line.split(/("(?:[^"\\]|\\.)*"|\/\/.*$)/).map((s, i) =>
    s.startsWith('"') ? (
      <b key={i}>{s}</b>
    ) : s.startsWith('//') ? (
      <span key={i} className="text-text-2">
        {s}
      </span>
    ) : (
      s
    ),
  );
}

export const CodeTitle = ({ d }: Ctx) => <Title>{d.code.file}</Title>;

export function CodeBody({ d, press }: Ctx) {
  const ref = useScrollTo(d.scroll[W] ?? 0);
  const text = useFile(d.code.file);
  return (
    <div className="flex h-full">
      <div className="hidden w-12 shrink-0 flex-col items-center gap-2 border-r-2 border-ink py-2 @md:flex">
        <Hit
          w={W}
          k="Explorer"
          press={press}
          label="Explorer"
          className={`grid size-9 place-items-center ${d.code.sidebar ? chosen : row}`}
        >
          <Icon d={Glyph.files} className="size-5" />
        </Hit>
      </div>
      {d.code.sidebar && (
        <div className="w-[128px] shrink-0 border-r-2 border-ink p-2 @lg:w-[190px]">
          <p className="px-2 pb-2 font-bold">nohandspilot</p>
          {FILE_NAMES.map((f) => (
            <Hit
              key={f}
              w={W}
              k={`file:${f}`}
              press={press}
              className={`flex w-full items-center gap-2 px-2 py-1 ${f === d.code.file ? chosen : row}`}
            >
              <Icon d={Glyph.file} className="hidden size-4 @lg:block" />
              <span className="truncate">{f}</span>
            </Hit>
          ))}
        </div>
      )}
      <div className="flex min-w-0 flex-1 flex-col">
        <div
          ref={ref}
          tabIndex={-1}
          className="min-h-0 flex-1 overflow-auto py-2 font-code text-[12px] leading-[18px]"
        >
          {text.split('\n').map((line, i) => (
            <div key={i} className="flex whitespace-pre">
              <span className="w-11 shrink-0 select-none pr-3 text-right text-text-2">{i + 1}</span>
              <span>
                <Line line={line} />
              </span>
            </div>
          ))}
        </div>
        {d.code.terminal && (
          <div className="h-[36%] shrink-0 border-t-2 border-ink px-4 py-2 font-code text-[12px]">
            <p className="mb-1 font-sans text-[13px] font-bold">Terminal</p>
            <p>
              ~/nohandspilot % <Caret />
            </p>
          </div>
        )}
      </div>
    </div>
  );
}
