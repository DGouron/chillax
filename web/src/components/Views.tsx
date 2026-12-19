import { useMemo, useState } from "react";
import type { CharacterState, Locale, Phase, PlanData, TabKey } from "../types";
import { dict } from "../lib/i18n";
import { activeSpec, bestReward, SPEC_OPTIONS } from "../lib/gearAdvisor";

interface Props {
  tab: TabKey;
  plan: PlanData;
  char: CharacterState;
  allChars: CharacterState[];
  locale: Locale;
  onToggleStep: (stepId: string, done: boolean) => void;
  onSelectChar: (key: string) => void;
  onChangeSpec: (spec: string) => void;
  onToggleFast: (fast: boolean) => void;
}

export function Views(props: Props) {
  switch (props.tab) {
    case "route":
      return <RouteView {...props} />;
    case "metiers":
      return <MetiersView {...props} />;
    case "sac":
      return <SacView {...props} />;
    case "decouvertes":
      return <DecouvertesView {...props} />;
    case "livres":
      return <LivresView {...props} />;
    case "quetes":
      return <QuetesView {...props} />;
    case "stats":
      return <StatsView {...props} />;
    case "persos":
      return <PersosView {...props} />;
  }
}

function stepIsDone(char: CharacterState, completed: Set<number>, step: { id: string; quests?: number[] }) {
  const manual = char.etapes[step.id];
  if (manual) return { done: manual.done, auto: false };
  if (step.quests?.length && step.quests.every((q) => completed.has(q))) {
    return { done: true, auto: true };
  }
  return { done: false, auto: false };
}

function RouteView({ plan, char, locale, onToggleStep, onToggleFast }: Props) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  const fastOn = Boolean(char.rapide?.on);
  const list: Phase[] = useMemo(() => {
    if (fastOn && plan.rapide?.length) return plan.rapide;
    return plan.phases.filter((p) => (!p.classe || p.classe === char.class) && (!p.faction || p.faction === char.faction));
  }, [fastOn, plan.phases, plan.rapide, char.class, char.faction]);

  const [selectedId, setSelectedId] = useState<string | null>(null);
  const selected = list.find((p) => p.id === selectedId) ?? list[0];

  const gearHints = useMemo(() => {
    if (!selected) return [];
    const hints: { item: string; source: string }[] = [];
    const pBest = bestReward(selected.recompenses, char);
    if (pBest) hints.push({ item: pBest.nom, source: selected.title });
    for (const s of selected.steps) {
      const sBest = bestReward(s.recompenses, char);
      if (sBest) hints.push({ item: sBest.nom, source: s.label });
    }
    return hints;
  }, [selected, char]);

  if (!selected) return null;
  const spec = activeSpec(char);

  return (
    <div className="split">
      <div className="panel panel-list">
        <div className="pill-row" style={{ margin: "4px 6px 8px" }}>
          <button type="button" className={`pill${!fastOn ? " active" : ""}`} onClick={() => onToggleFast(false)}>
            {t.routeModeNormal}
          </button>
          <button type="button" className={`pill${fastOn ? " active" : ""}`} onClick={() => onToggleFast(true)}>
            {t.routeModeFast}
          </button>
        </div>
        {list.map((phase, idx) => {
          const doneCount = phase.steps.filter((s) => stepIsDone(char, completed, s).done).length;
          const allDone = phase.steps.length > 0 && doneCount === phase.steps.length;
          return (
            <button
              key={phase.id}
              type="button"
              className={`list-item${selected.id === phase.id ? " selected" : ""}`}
              onClick={() => setSelectedId(phase.id)}
            >
              <span className={`pin${allDone ? " done" : ""}`}>{allDone ? "✓" : idx + 1}</span>
              <span>
                <span className="item-title">{phase.title}</span>
                <span className="item-sub">
                  {phase.when ?? phase.zone} · {doneCount}/{phase.steps.length}
                </span>
              </span>
            </button>
          );
        })}
      </div>

      <article className="panel">
        <div className="brand-eyebrow">
          {selected.when ?? ""} {selected.zone ? `· ${selected.zone}` : ""}
        </div>
        <h2 className="detail-h">{selected.title}</h2>
        {selected.why && <p className="detail-why">{selected.why}</p>}
        {selected.trajet && (
          <div className="card-accent">
            <div className="badge-gold">{t.routeModeFast}</div>
            <div>{selected.trajet}</div>
          </div>
        )}

        <div className="card-accent">
          <div className="badge-gold">
            {t.gearRecommended} · {t.specLabel}: {spec}
          </div>
          {gearHints.length > 0 ? (
            <ul style={{ margin: "6px 0 0", paddingLeft: 18 }}>
              {gearHints.map((h, i) => (
                <li key={i}>
                  <strong>{h.item}</strong> <span className="item-sub" style={{ display: "inline" }}>— {h.source}</span>
                </li>
              ))}
            </ul>
          ) : (
            <div className="item-sub" style={{ marginTop: 4 }}>{t.noRewards}</div>
          )}
        </div>

        <div className="section-h">{t.stepsHeading}</div>
        {selected.steps.map((step) => {
          const st = stepIsDone(char, completed, step);
          return (
            <label key={step.id} className="step-row">
              <input
                type="checkbox"
                checked={st.done}
                disabled={st.auto}
                onChange={(e) => onToggleStep(step.id, e.target.checked)}
              />
              <div>
                <div>
                  <strong>{step.label}</strong>{" "}
                  {st.auto && <span className="badge-ok">· {t.autoQuest}</span>}
                  {!st.auto && step.option && <span className="badge-azure">· {t.optional}</span>}
                </div>
                {step.detail && <div className="item-sub">{step.detail}</div>}
              </div>
            </label>
          );
        })}

        {!fastOn && (plan.alternatives?.length ?? 0) > 0 && (
          <>
            <div className="section-h">{t.altZonesHeading}</div>
            <div className="pill-row">
              {plan.alternatives!.map((alt) => (
                <span key={alt.id} className="pill">
                  {alt.court ?? alt.title} ({alt.when ?? ""})
                </span>
              ))}
            </div>
          </>
        )}
      </article>
    </div>
  );
}

function MetiersView({ plan, char }: Props) {
  const list = (plan.objectifs ?? []).filter((o) => !o.classe || o.classe === char.class);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const selected = list.find((o) => o.id === selectedId) ?? list[0];
  if (!selected) return null;
  const known = char.skills.find((s) => s.name === selected.skill);

  return (
    <div className="split">
      <div className="panel panel-list">
        {list.map((obj) => {
          const sk = char.skills.find((s) => s.name === obj.skill);
          return (
            <button
              key={obj.id}
              type="button"
              className={`list-item${selected.id === obj.id ? " selected" : ""}`}
              onClick={() => setSelectedId(obj.id)}
            >
              <span className="pin">{sk ? sk.rank : "—"}</span>
              <span>
                <span className="item-title">{obj.titre}</span>
                <span className="item-sub">{sk ? `${sk.rank}/${sk.max}` : `${obj.paliers.length} étapes`}</span>
              </span>
            </button>
          );
        })}
      </div>
      <article className="panel">
        <div className="brand-eyebrow">{known ? `${known.rank} / ${known.max}` : selected.skill ?? ""}</div>
        <h2 className="detail-h">{selected.titre}</h2>
        {selected.pourquoi && <p className="detail-why">{selected.pourquoi}</p>}
        {selected.paliers.map((pal) => (
          <div key={pal.id} className="step-row">
            <div>
              <strong>{pal.label}</strong>{" "}
              {(pal.de != null || pal.a != null) && (
                <span className="badge-azure">
                  {pal.de ?? "?"}–{pal.a ?? "?"}
                </span>
              )}
              {pal.recette?.nom && (
                <div className="item-sub">
                  {pal.recette.nom} {pal.recette.fois ? `×${pal.recette.fois}` : ""}
                  {pal.recette.compos?.length
                    ? ` · ${pal.recette.compos.map((c) => `${c.qte}× ${c.nom}`).join(", ")}`
                    : ""}
                </div>
              )}
            </div>
          </div>
        ))}
      </article>
    </div>
  );
}

function SacView({ char, locale }: Props) {
  const t = dict(locale);
  const hasSkill = (name: string) => char.skills.some((s) => s.name === name);
  return (
    <div className="panel">
      <h2 className="detail-h">{t.bagRulesTitle}</h2>
      <p className="detail-why">{t.bagNeutralHint}</p>
      <div className="grid-cards">
        <div className="step-row">
          <div>
            <strong>{t.bagKeepOre}</strong>
            <div className="badge-ok">{hasSkill("Forge") ? "ACTIVE" : "HV"}</div>
          </div>
        </div>
        <div className="step-row">
          <div>
            <strong>{t.bagKeepCloth}</strong>
            <div className="badge-ok">{hasSkill("Couture") ? "ACTIVE" : "HV"}</div>
          </div>
        </div>
        <div className="step-row">
          <div>
            <strong>{t.bagDisenchant}</strong>
            <div className="badge-ok">{hasSkill("Enchantement") ? "ACTIVE" : "HV"}</div>
          </div>
        </div>
        <div className="step-row">
          <div>
            <strong>{t.bagVendorSell}</strong>
            <div className="badge-azure">OK</div>
          </div>
        </div>
      </div>
    </div>
  );
}

function DecouvertesView({ plan, char, locale, onToggleStep }: Props) {
  const t = dict(locale);
  const [revealed, setRevealed] = useState<Set<string>>(() => new Set());
  const list = plan.decouvertes ?? [];

  function toggleReveal(id: string) {
    setRevealed((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  return (
    <div className="grid-cards">
      {list.map((d) => {
        const key = `dec-${d.id}`;
        const done = Boolean(char.etapes[key]?.done);
        const open = revealed.has(d.id);
        return (
          <article key={d.id} className="panel">
            <div className="brand-eyebrow">{d.zone} · {d.type ?? "secret"}</div>
            <h3 style={{ fontFamily: "var(--font-display)", margin: "4px 0 6px" }}>
              {d.titre ?? d.zone}
            </h3>
            <p className="detail-why">{d.indice}</p>
            {open && d.lieu && <div className="card-accent">{d.lieu}</div>}
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginTop: 10 }}>
              <button type="button" className="btn" onClick={() => toggleReveal(d.id)}>
                {open ? t.hide : t.reveal}
              </button>
              <label style={{ display: "flex", gap: 6, alignItems: "center" }}>
                <input type="checkbox" checked={done} onChange={(e) => onToggleStep(key, e.target.checked)} />
                <span>{t.found}</span>
              </label>
            </div>
          </article>
        );
      })}
    </div>
  );
}

function LivresView({ plan, char, locale }: Props) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  const books = plan.livres?.livres ?? [];
  const tiers = plan.livres?.paliers ?? [];
  const spec = activeSpec(char);

  return (
    <div className="panel">
      <div className="brand-eyebrow">
        {books.length} {t.booksCount} · {t.specLabel}: {spec}
      </div>
      <div className="section-h">{t.booksTiers}</div>
      <div className="grid-cards">
        {tiers.map((tier) => {
          const rec = bestReward(tier.recompenses, char);
          return (
            <div key={tier.livres} className="card-accent">
              <div className="badge-gold">{tier.livres} livres</div>
              {rec && (
                <div style={{ marginTop: 4 }}>
                  ★ <strong>{rec.nom}</strong> <span className="item-sub" style={{ display: "inline" }}>({t.booksRecommended})</span>
                </div>
              )}
              <div className="item-sub" style={{ marginTop: 4 }}>
                {(tier.recompenses ?? []).map((r) => r.nom).join(" · ")}
              </div>
            </div>
          );
        })}
      </div>

      <div className="section-h">Liste</div>
      <table className="table">
        <thead>
          <tr>
            <th>Livre</th>
            <th>Zone</th>
            <th>XP</th>
            <th>État</th>
          </tr>
        </thead>
        <tbody>
          {books.map((b) => {
            const done = completed.has(b.quete);
            return (
              <tr key={b.quete}>
                <td>{b.nom ?? b.titre ?? `#${b.quete}`}</td>
                <td>{b.zone ?? b.lieux?.[0]?.zone ?? b.ou?.[0]?.zone ?? "—"}</td>
                <td className="num">{b.xp ?? "—"}</td>
                <td>{done ? <span className="badge-ok">✓</span> : "—"}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

function QuetesView({ plan, char, locale }: Props) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  return (
    <div className="panel">
      <h2 className="detail-h">{t.chainsHeading}</h2>
      {(plan.chains ?? []).map((chain) => (
        <div key={chain.title} className="card-accent">
          <strong>{chain.title}</strong>
          <div className="chain-row">
            {chain.nodes.map(([qid, label]) => (
              <span key={qid} className={`chain-node${completed.has(qid) ? " done" : ""}`}>
                {completed.has(qid) ? "✓ " : ""}
                {label}
              </span>
            ))}
          </div>
        </div>
      ))}
    </div>
  );
}

function StatsView({ char, locale }: Props) {
  const t = dict(locale);
  const checked = Object.values(char.etapes).filter((e) => e.done).length;
  const gold = char.money != null ? `${Math.floor(char.money / 10000)} po` : "—";
  return (
    <div className="grid-cards">
      <div className="panel">
        <div className="brand-eyebrow">{t.paceLevel}</div>
        <div className="kpi">{char.level} / 60</div>
      </div>
      <div className="panel">
        <div className="brand-eyebrow">{t.paceQuests}</div>
        <div className="kpi">{char.completed.length}</div>
      </div>
      <div className="panel">
        <div className="brand-eyebrow">{t.paceSteps}</div>
        <div className="kpi">{checked}</div>
      </div>
      <div className="panel">
        <div className="brand-eyebrow">{t.paceGold}</div>
        <div className="kpi">{gold}</div>
      </div>
    </div>
  );
}

function PersosView({ allChars, char, locale, onSelectChar, onChangeSpec }: Props) {
  const t = dict(locale);
  const specChoices = SPEC_OPTIONS[char.class] ?? [];
  const currentSpec = activeSpec(char);
  return (
    <div className="panel">
      <h2 className="detail-h">{t.charsHeading}</h2>
      <p className="detail-why">{t.charsHint}</p>
      <div className="grid-cards">
        {allChars.map((c) => {
          const active = c.key === char.key;
          return (
            <button
              key={c.key}
              type="button"
              className={`panel${active ? " card-accent" : ""}`}
              style={{ textAlign: "left", margin: 0 }}
              onClick={() => onSelectChar(c.key)}
            >
              <div className="brand-eyebrow">{c.class} · {c.faction ?? "Alliance"}</div>
              <div style={{ fontFamily: "var(--font-display)", fontSize: "1.2rem", margin: "4px 0" }}>{c.name}</div>
              <div className="item-sub">
                {t.paceLevel} {c.level} · {c.zone ?? "—"}
              </div>
              {active && <div className="badge-gold" style={{ marginTop: 6 }}>{t.activeChar}</div>}
            </button>
          );
        })}
      </div>

      {specChoices.length > 0 && (
        <>
          <div className="section-h">{t.specLabel} ({char.class})</div>
          <div className="pill-row">
            {specChoices.map((s) => (
              <button
                key={s.id}
                type="button"
                className={`pill${currentSpec === s.id ? " active" : ""}`}
                onClick={() => onChangeSpec(s.id)}
              >
                {s.label}
              </button>
            ))}
          </div>
        </>
      )}
    </div>
  );
}
