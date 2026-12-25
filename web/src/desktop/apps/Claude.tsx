import { Glyph, Icon } from '../draw';
import { CHATS } from '../sim';
import { Caret, Hit, row, type Ctx } from './kit';

export function ClaudeBody({ d, press }: Ctx) {
  const c = d.claude;
  const typing = d.focus === 'composer';
  return (
    <div className="flex h-full">
      {c.sidebar && (
        <aside className="hidden w-[190px] shrink-0 space-y-0.5 border-r-2 border-ink p-2 @md:block">
          <Hit
            w="Claude"
            k="New chat"
            press={press}
            className={`flex w-full items-center gap-2 px-2 py-1.5 font-bold ${row}`}
          >
            <Icon d={Glyph.plus} />
            New chat
          </Hit>
          {CHATS.map((chat) => (
            <Hit
              key={chat}
              w="Claude"
              k={`chat:${chat}`}
              press={press}
              className={`block w-full truncate px-2 py-1.5 ${row}`}
            >
              {chat}
            </Hit>
          ))}
        </aside>
      )}
      <div className="flex min-w-0 flex-1 flex-col">
        <div className="min-h-0 flex-1 space-y-4 overflow-auto p-5">
          {c.messages.length ? (
            c.messages.map((m, i) => (
              <div key={i} className="space-y-2">
                <p className="ml-auto w-fit max-w-[85%] rounded-[16px] bg-ink px-4 py-2 text-[16px] text-paper">
                  {m}
                </p>
                <p className="text-text-2">On your Mac, Claude answers here.</p>
              </div>
            ))
          ) : (
            <p className="quiet grid h-full place-items-center text-[30px]">Start a new chat</p>
          )}
        </div>
        <div
          className={`m-4 mt-0 flex min-h-[64px] items-start gap-2 rounded-[16px] border-2 border-ink p-3 text-[16px] ${typing ? 'outline-2 outline-ink' : ''}`}
        >
          <p className="flex-1">
            {c.draft || (typing ? '' : <span className="text-text-2">Write a message</span>)}
            {typing && <Caret />}
          </p>
          {c.draft.trim() && (
            <Hit
              w="Claude"
              k="Send"
              press={press}
              label="Send"
              className="tongue-badge grid size-8 place-items-center bg-ink text-paper"
            >
              <Icon d={Glyph.send} />
            </Hit>
          )}
        </div>
      </div>
    </div>
  );
}
