import { Fragment, useMemo, useState } from "react";
import type { CharacterState, Locale, Phase, PlanData, TabKey } from "../types";
import { dict } from "../lib/i18n";
import { activeSpec, bestReward, SPEC_OPTIONS } from "../lib/gearAdvisor";
import { directCharacter } from "../lib/director";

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
  onPinGoal: (id: string | undefined) => void;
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

function RouteView({ plan, char, locale, onToggleStep, onToggleFast, onPinGoal }: Props) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  const fastOn = Boolean(char.rapide?.on);
  const [query, setQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState<"all" | "todo" | "done">("all");
  const [previewAltId, setPreviewAltId] = useState<string | null>(null);
  const director = useMemo(() => directCharacter(plan, char, locale), [plan, char, locale]);

  const baseList: Phase[] = useMemo(() => {
    if (fastOn && plan.rapide?.length) return plan.rapide;
    return plan.phases.filter((p) => (!p.classe || p.classe === char.class) && (!p.faction || p.faction === char.faction));
  }, [fastOn, plan.phases, plan.rapide, char.class, char.faction]);

  const enriched = useMemo(() => {
    let foundFirstTodo = false;
    return baseList.map((phase) => {
      const doneCount = phase.steps.filter((s) => stepIsDone(char, completed, s).done).length;
      const allDone = phase.steps.length > 0 && doneCount === phase.steps.length;
      const isCurrent = !allDone && !foundFirstTodo;
      if (isCurrent) foundFirstTodo = true;
      return { phase, doneCount, allDone, isCurrent };
    });
  }, [baseList, char, completed]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return enriched.filter(({ phase, allDone }) => {
      if (statusFilter === "done" && !allDone) return false;
      if (statusFilter === "todo" && allDone) return false;
      if (!q) return true;
      return (
        phase.title.toLowerCase().includes(q) ||
        (phase.zone ?? "").toLowerCase().includes(q) ||
        phase.steps.some((s) => s.label.toLowerCase().includes(q))
      );
    });
  }, [enriched, query, statusFilter]);

  const [selectedId, setSelectedId] = useState<string | null>(null);
  const previewAlt = !fastOn ? plan.alternatives?.find((a) => a.id === previewAltId) ?? null : null;
  const activeEntry = filtered.find((e) => e.phase.id === selectedId) ?? filtered[0] ?? enriched[0];
  const selected = previewAlt ?? activeEntry?.phase;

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
  const doneSteps = selected.steps.filter((s) => stepIsDone(char, completed, s).done).length;
  const pct = selected.steps.length > 0 ? Math.round((doneSteps / selected.steps.length) * 100) : 0;

  function jumpToCandidate(candId: string, isAlt: boolean, pin: boolean) {
    if (pin) onPinGoal(candId);
    if (isAlt) {
      setPreviewAltId(candId);
    } else {
      setPreviewAltId(null);
      setSelectedId(candId);
    }
  }

  return (
    <div>
      {director.primary && (
        <section className="panel card-accent" style={{ marginBottom: 20 }}>
          <div className="detail-head" style={{ alignItems: "center" }}>
            <div>
              <div className="badge-accent">
                {locale === "en" ? "Adaptive GPS · Recommended right now" : "GPS adaptatif · Recommandé maintenant"}
                {director.primary.pinned ? (locale === "en" ? " · Pinned" : " · Épinglé") : ""}
              </div>
              <div style={{ fontFamily: "var(--font-display)", fontSize: "1.22rem", marginTop: 3 }}>
                {director.primary.phase.title}
              </div>
              <div className="item-sub" style={{ marginTop: 2 }}>{director.primary.summary}</div>
            </div>
            <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
              <button
                type="button"
                className="btn btn-accent"
                onClick={() => jumpToCandidate(director.primary!.id, director.primary!.isAlternative, true)}
              >
                {locale === "en" ? "Follow" : "Suivre"}
              </button>
              {director.pinned && (
                <button type="button" className="btn" onClick={() => onPinGoal(undefined)}>
                  {locale === "en" ? "Auto" : "Auto"}
                </button>
              )}
            </div>
          </div>
          {director.alternatives.length > 0 && (
            <div className="pill-row" style={{ marginTop: 12 }}>
              <span className="item-sub" style={{ alignSelf: "center", marginRight: 4 }}>
                {locale === "en" ? "Other options:" : "Autres pistes :"}
              </span>
              {director.alternatives.map((alt) => (
                <button
                  key={alt.id}
                  type="button"
                  className="pill"
                  onClick={() => jumpToCandidate(alt.id, alt.isAlternative, false)}
                >
                  <strong>{alt.phase.title}</strong> · {alt.reasons[0]}
                </button>
              ))}
            </div>
          )}
        </section>
      )}
      <div className="split">
      <aside className="panel sidebar">
        <div className="sidebar-controls">
          <div className="pill-row">
            <button
              type="button"
              className={`pill${!fastOn ? " active" : ""}`}
              onClick={() => {
                setPreviewAltId(null);
                onToggleFast(false);
              }}
            >
              {t.routeModeNormal}
            </button>
            <button
              type="button"
              className={`pill${fastOn ? " active" : ""}`}
              onClick={() => {
                setPreviewAltId(null);
                onToggleFast(true);
              }}
            >
              {t.routeModeFast}
            </button>
          </div>
          <input
            id="route-search"
            name="route-search"
            type="search"
            className="search-input"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder={locale === "en" ? "Filter zones or steps..." : "Filtrer zones ou étapes..."}
          />
          <div className="pill-row">
            {(["all", "todo", "done"] as const).map((f) => (
              <button
                key={f}
                type="button"
                className={`pill${statusFilter === f ? " active" : ""}`}
                onClick={() => setStatusFilter(f)}
              >
                {f === "all"
                  ? locale === "en" ? "All" : "Toutes"
                  : f === "todo"
                  ? locale === "en" ? "To do" : "À faire"
                  : locale === "en" ? "Done" : "Faites"}
              </button>
            ))}
          </div>
        </div>

        <div className="panel-list">
          {filtered.length === 0 && (
            <div className="empty-state">{locale === "en" ? "No matching phase." : "Aucune phase correspondante."}</div>
          )}
          {filtered.map(({ phase, doneCount, allDone, isCurrent }) => {
            const idx = baseList.indexOf(phase);
            const isSel = !previewAlt && selected.id === phase.id;
            return (
              <button
                key={phase.id}
                type="button"
                className={`timeline-item${isSel ? " selected" : ""}${allDone ? " is-done" : ""}`}
                onClick={() => {
                  setPreviewAltId(null);
                  setSelectedId(phase.id);
                }}
              >
                <span className={`pin${allDone ? " done" : isCurrent ? " now" : ""}`}>
                  {allDone ? "✓" : idx + 1}
                </span>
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
      </aside>

      <article key={selected.id} className="panel view-enter">
        <div className="detail-head">
          <div>
            <div className="brand-eyebrow">
              {previewAlt ? (locale === "en" ? "ALTERNATIVE ZONE · " : "ZONE ALTERNATIVE · ") : ""}
              {selected.when ?? ""} {selected.zone ? `· ${selected.zone}` : ""}
            </div>
            <h2 className="detail-h">{selected.title}</h2>
          </div>
          {previewAlt && (
            <button type="button" className="btn" onClick={() => setPreviewAltId(null)}>
              {locale === "en" ? "Back to main route" : "Retour à la route"}
            </button>
          )}
        </div>

        <div className="progress-wrap">
          <div className="progress-meta">
            <span>
              {doneSteps} / {selected.steps.length} {locale === "en" ? "steps completed" : "étapes terminées"}
            </span>
            <span>{pct}%</span>
          </div>
          <div className="progress-bar">
            <div className="progress-fill" style={{ width: `${pct}%` }} />
          </div>
        </div>

        {selected.why && <p className="detail-why">{selected.why}</p>}

        {selected.trajet && (
          <div className="card-accent">
            <div className="badge-accent">{t.routeModeFast}</div>
            <div style={{ marginTop: 4 }}>{selected.trajet}</div>
          </div>
        )}

        {gearHints.length > 0 ? (
          <div className="card-accent">
            <div className="badge-accent">
              {t.gearRecommended} · {t.specLabel}: {spec}
            </div>
            <ul style={{ margin: "6px 0 0", paddingLeft: 18 }}>
              {gearHints.map((h, i) => (
                <li key={i}>
                  <strong>{h.item}</strong>{" "}
                  <span className="item-sub" style={{ display: "inline" }}>— {h.source}</span>
                </li>
              ))}
            </ul>
          </div>
        ) : (
          <p className="note-subtle">
            {t.gearRecommended} ({spec}) · {t.noRewards}
          </p>
        )}

        <div className="section-h">{t.stepsHeading}</div>
        {selected.steps.map((step, i) => {
          const st = stepIsDone(char, completed, step);
          return (
            <label
              key={step.id}
              className={`step-row${st.done ? " checked" : ""}`}
              style={{ animationDelay: `${Math.min(i * 35, 240)}ms` }}
            >
              <input
                type="checkbox"
                checked={st.done}
                disabled={st.auto}
                onChange={(e) => onToggleStep(step.id, e.target.checked)}
              />
              <div>
                <div className="step-label">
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
                <button
                  key={alt.id}
                  type="button"
                  className={`pill${previewAltId === alt.id ? " active" : ""}`}
                  onClick={() => setPreviewAltId(previewAltId === alt.id ? null : alt.id)}
                >
                  {alt.court ?? alt.title} · {alt.when ?? ""}
                </button>
              ))}
            </div>
          </>
        )}
      </article>
      </div>
    </div>
  );
}

function MetiersView({ plan, char, locale }: Props) {
  const list = (plan.objectifs ?? []).filter((o) => !o.classe || o.classe === char.class);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const selected = list.find((o) => o.id === selectedId) ?? list[0];
  if (!selected) return null;
  const known = char.skills.find((s) => s.name === selected.skill);
  const pct = known ? Math.min(100, Math.round((known.rank / (selected.cible ?? 300)) * 100)) : 0;

  return (
    <div className="split">
      <aside className="panel sidebar">
        <div className="panel-list">
          {list.map((obj) => {
            const sk = char.skills.find((s) => s.name === obj.skill);
            return (
              <button
                key={obj.id}
                type="button"
                className={`timeline-item${selected.id === obj.id ? " selected" : ""}`}
                onClick={() => setSelectedId(obj.id)}
              >
                <span className={`pin${sk ? " now" : ""}`}>{sk ? sk.rank : "—"}</span>
                <span>
                  <span className="item-title">{obj.titre}</span>
                  <span className="item-sub">
                    {sk ? `${sk.rank}/${sk.max}` : `${obj.paliers.length} ${locale === "en" ? "steps" : "étapes"}`}
                  </span>
                </span>
              </button>
            );
          })}
        </div>
      </aside>
      <article key={selected.id} className="panel view-enter">
        <div className="brand-eyebrow">{known ? `${known.rank} / ${known.max}` : selected.skill ?? ""}</div>
        <h2 className="detail-h">{selected.titre}</h2>
        {known && (
          <div className="progress-wrap">
            <div className="progress-meta">
              <span>{known.rank} / {selected.cible ?? 300}</span>
              <span>{pct}%</span>
            </div>
            <div className="progress-bar">
              <div className="progress-fill" style={{ width: `${pct}%` }} />
            </div>
          </div>
        )}
        {selected.pourquoi && <p className="detail-why">{selected.pourquoi}</p>}
        {selected.paliers.map((pal, i) => (
          <div key={pal.id} className="step-row" style={{ animationDelay: `${Math.min(i * 25, 220)}ms` }}>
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
  const rules = [
    { label: t.bagKeepOre, active: hasSkill("Forge"), tag: hasSkill("Forge") ? "ACTIVE" : "AH / HV" },
    { label: t.bagKeepCloth, active: hasSkill("Couture"), tag: hasSkill("Couture") ? "ACTIVE" : "AH / HV" },
    { label: t.bagDisenchant, active: hasSkill("Enchantement"), tag: hasSkill("Enchantement") ? "ACTIVE" : "AH / HV" },
    { label: t.bagVendorSell, active: true, tag: "OK" },
  ];
  return (
    <div className="panel">
      <h2 className="detail-h">{t.bagRulesTitle}</h2>
      <p className="detail-why">{t.bagNeutralHint}</p>
      <div className="grid-cards">
        {rules.map((r, i) => (
          <div key={r.label} className="step-row card-hover" style={{ animationDelay: `${i * 55}ms`, marginBottom: 0 }}>
            <div>
              <strong>{r.label}</strong>
              <div className={r.active ? "badge-ok" : "badge-azure"} style={{ marginTop: 4 }}>{r.tag}</div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

function DecouvertesView({ plan, char, locale, onToggleStep }: Props) {
  const t = dict(locale);
  const [revealed, setRevealed] = useState<Set<string>>(() => new Set());
  const [zone, setZone] = useState("ALL");
  const list = plan.decouvertes ?? [];
  const zones = useMemo(() => Array.from(new Set(list.map((d) => d.zone))).sort(), [list]);
  const visible = zone === "ALL" ? list : list.filter((d) => d.zone === zone);

  function toggleReveal(id: string) {
    setRevealed((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  return (
    <div>
      <div className="pill-row" style={{ marginBottom: 16 }}>
        <button type="button" className={`pill${zone === "ALL" ? " active" : ""}`} onClick={() => setZone("ALL")}>
          {locale === "en" ? "All zones" : "Toutes les zones"} ({list.length})
        </button>
        {zones.map((z) => (
          <button key={z} type="button" className={`pill${zone === z ? " active" : ""}`} onClick={() => setZone(z)}>
            {z}
          </button>
        ))}
      </div>

      <div className="grid-cards">
        {visible.map((d, i) => {
          const key = `dec-${d.id}`;
          const done = Boolean(char.etapes[key]?.done);
          const open = revealed.has(d.id);
          return (
            <article key={d.id} className="panel card-hover" style={{ animationDelay: `${Math.min(i * 30, 240)}ms` }}>
              <div className="brand-eyebrow">{d.zone} · {d.type ?? "secret"}</div>
              <h3 style={{ fontFamily: "var(--font-display)", margin: "6px 0 8px", fontSize: "1.08rem" }}>
                {d.titre ?? d.zone}
              </h3>
              <p className="detail-why" style={{ marginBottom: 10 }}>{d.indice}</p>

              <div className={`spoiler-wrap${open && d.lieu ? " open" : ""}`}>
                <div className="spoiler-inner">
                  <div className="card-accent" style={{ margin: "0 0 12px" }}>{d.lieu}</div>
                </div>
              </div>

              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 8 }}>
                <button type="button" className="btn" onClick={() => toggleReveal(d.id)}>
                  {open ? t.hide : t.reveal}
                </button>
                <label style={{ display: "flex", gap: 6, alignItems: "center", cursor: "pointer" }}>
                  <input type="checkbox" checked={done} onChange={(e) => onToggleStep(key, e.target.checked)} />
                  <span>{t.found}</span>
                </label>
              </div>
            </article>
          );
        })}
      </div>
    </div>
  );
}

function LivresView({ plan, char, locale }: Props) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  const [query, setQuery] = useState("");
  const [filter, setFilter] = useState<"all" | "todo" | "done">("all");
  const books = plan.livres?.livres ?? [];
  const tiers = plan.livres?.paliers ?? [];
  const spec = activeSpec(char);
  const doneCount = books.filter((b) => completed.has(b.quete)).length;
  const pct = books.length ? Math.round((doneCount / books.length) * 100) : 0;

  const filtered = books.filter((b) => {
    const done = completed.has(b.quete);
    if (filter === "done" && !done) return false;
    if (filter === "todo" && done) return false;
    const q = query.trim().toLowerCase();
    if (!q) return true;
    const name = (b.nom ?? b.titre ?? "").toLowerCase();
    const z = (b.zone ?? b.lieux?.[0]?.zone ?? b.ou?.[0]?.zone ?? "").toLowerCase();
    return name.includes(q) || z.includes(q);
  });

  return (
    <div className="panel">
      <div className="brand-eyebrow">
        {doneCount} / {books.length} {t.booksCount} · {t.specLabel}: {spec}
      </div>
      <div className="progress-wrap">
        <div className="progress-meta">
          <span>{t.booksTiers}</span>
          <span>{pct}%</span>
        </div>
        <div className="progress-bar">
          <div className="progress-fill" style={{ width: `${pct}%` }} />
        </div>
      </div>

      <div className="grid-cards">
        {tiers.map((tier, i) => {
          const rec = bestReward(tier.recompenses, char);
          return (
            <div key={tier.livres} className="card-accent card-hover" style={{ margin: 0, animationDelay: `${i * 55}ms` }}>
              <div className="badge-accent">{tier.livres} {locale === "en" ? "books" : "livres"}</div>
              {rec && (
                <div style={{ marginTop: 6 }}>
                  ★ <strong>{rec.nom}</strong> <span className="item-sub" style={{ display: "inline" }}>({t.booksRecommended})</span>
                </div>
              )}
              <div className="item-sub" style={{ marginTop: 6 }}>
                {(tier.recompenses ?? []).map((r) => r.nom).join(" · ")}
              </div>
            </div>
          );
        })}
      </div>

      <div style={{ display: "flex", flexWrap: "wrap", gap: 10, justifyContent: "space-between", alignItems: "center", marginTop: 22 }}>
        <div className="pill-row">
          {(["all", "todo", "done"] as const).map((f) => (
            <button key={f} type="button" className={`pill${filter === f ? " active" : ""}`} onClick={() => setFilter(f)}>
              {f === "all" ? (locale === "en" ? "All" : "Tous") : f === "todo" ? (locale === "en" ? "Missing" : "À trouver") : (locale === "en" ? "Found" : "Trouvés")}
            </button>
          ))}
        </div>
        <input
          id="books-search"
          name="books-search"
          type="search"
          className="search-input"
          style={{ maxWidth: 260 }}
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder={locale === "en" ? "Search book or zone..." : "Chercher un livre ou une zone..."}
        />
      </div>

      <div style={{ overflowX: "auto", marginTop: 10 }}>
        <table className="table">
          <thead>
            <tr>
              <th>{locale === "en" ? "Book" : "Livre"}</th>
              <th>Zone</th>
              <th>XP</th>
              <th>{locale === "en" ? "State" : "État"}</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((b) => {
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
    </div>
  );
}

function QuetesView({ plan, char, locale }: Props) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  return (
    <div className="panel">
      <h2 className="detail-h">{t.chainsHeading}</h2>
      {(plan.chains ?? []).map((chain) => {
        const doneCount = chain.nodes.filter(([qid]) => completed.has(qid)).length;
        return (
          <div key={chain.title} className="card-accent card-hover">
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <strong>{chain.title}</strong>
              <span className="badge-accent">{doneCount} / {chain.nodes.length}</span>
            </div>
            <div className="chain-row">
              {chain.nodes.map(([qid, label], idx) => (
                <Fragment key={qid}>
                  <span className={`chain-node${completed.has(qid) ? " done" : ""}`}>
                    {completed.has(qid) ? "✓ " : ""}
                    {label}
                  </span>
                  {idx < chain.nodes.length - 1 && <span className="chain-arrow">→</span>}
                </Fragment>
              ))}
            </div>
          </div>
        );
      })}
    </div>
  );
}

function StatsView({ char, locale }: Props) {
  const t = dict(locale);
  const checked = Object.values(char.etapes).filter((e) => e.done).length;
  const gold = char.money != null ? `${Math.floor(char.money / 10000)} po` : "—";
  const xpPct = char.xp != null && char.xpMax ? Math.round((char.xp / char.xpMax) * 100) : null;
  const kpis = [
    { label: t.paceLevel, value: `${char.level} / 60` },
    { label: t.paceQuests, value: String(char.completed.length) },
    { label: t.paceSteps, value: String(checked) },
    { label: t.paceGold, value: gold },
  ];
  return (
    <div className="panel">
      <div className="grid-cards">
        {kpis.map((k, i) => (
          <div key={k.label} className="step-row card-hover" style={{ animationDelay: `${i * 55}ms`, marginBottom: 0, display: "block" }}>
            <div className="brand-eyebrow">{k.label}</div>
            <div className="kpi">{k.value}</div>
          </div>
        ))}
      </div>
      {xpPct != null && (
        <div className="progress-wrap" style={{ marginTop: 22 }}>
          <div className="progress-meta">
            <span>XP {char.xp?.toLocaleString()} / {char.xpMax?.toLocaleString()}</span>
            <span>{xpPct}%</span>
          </div>
          <div className="progress-bar">
            <div className="progress-fill" style={{ width: `${xpPct}%` }} />
          </div>
        </div>
      )}
    </div>
  );
}

function PersosView({ plan, allChars, char, locale, onSelectChar, onChangeSpec }: Props) {
  const t = dict(locale);
  const specChoices = SPEC_OPTIONS[char.class] ?? [];
  const currentSpec = activeSpec(char);
  const order =
    plan.talentOrders?.[char.class]?.[currentSpec] ??
    (plan.talentClasse === char.class ? plan.talentOrder : undefined);
  const talentEntries = order
    ? Object.entries(order)
        .map(([lv, name]) => [Number(lv), name] as const)
        .sort((a, b) => a[0] - b[0])
    : [];
  const nextTalent = order?.[String(char.level + 1)];

  return (
    <div className="panel">
      <h2 className="detail-h">{t.charsHeading}</h2>
      <p className="detail-why">{t.charsHint}</p>
      <div className="grid-cards">
        {allChars.map((c, i) => {
          const active = c.key === char.key;
          return (
            <button
              key={c.key}
              type="button"
              className={`panel card-hover${active ? " card-accent" : ""}`}
              style={{ textAlign: "left", margin: 0, animationDelay: `${i * 60}ms` }}
              onClick={() => onSelectChar(c.key)}
            >
              <div className="brand-eyebrow">{c.class} · {c.faction ?? "Alliance"}</div>
              <div style={{ fontFamily: "var(--font-display)", fontSize: "1.22rem", margin: "4px 0" }}>{c.name}</div>
              <div className="item-sub">
                {t.paceLevel} {c.level} · {c.zone ?? "—"}
              </div>
              {active && <div className="badge-accent" style={{ marginTop: 8 }}>{t.activeChar}</div>}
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

      {talentEntries.length > 0 && (
        <>
          <div className="section-h">
            {locale === "en" ? `Talents 10–60 (${currentSpec})` : `Ordre des talents 10–60 (${currentSpec})`}
          </div>
          {nextTalent && (
            <div className="card-accent">
              <div className="badge-accent">
                {locale === "en" ? `Next point · Level ${char.level + 1}` : `Prochain point · Niveau ${char.level + 1}`}
              </div>
              <strong style={{ display: "block", marginTop: 4 }}>{nextTalent}</strong>
            </div>
          )}
          <div className="chain-row">
            {talentEntries.map(([lv, name]) => {
              const spent = lv <= char.level;
              const isNext = lv === char.level + 1;
              return (
                <span
                  key={lv}
                  className={`chain-node${spent ? " done" : ""}`}
                  style={isNext ? { borderColor: "var(--accent)", color: "var(--accent)", background: "var(--accent-soft)" } : undefined}
                >
                  <span className="num">{lv}</span> · {name}
                </span>
              );
            })}
          </div>
        </>
      )}
    </div>
  );
}
