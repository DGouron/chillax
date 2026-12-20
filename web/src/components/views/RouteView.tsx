import { useMemo, useState } from "react";
import type { Phase } from "../../types";
import { dict } from "../../lib/i18n";
import { activeSpec, bestReward } from "../../lib/gearAdvisor";
import { directCharacter } from "../../lib/director";
import { stepIsDone, type ViewProps } from "./shared";

export function RouteView({ plan, char, locale, onToggleStep, onToggleFast, onPinGoal, onToggleGuideAlways }: ViewProps) {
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
              <button
                type="button"
                className={`pill${char.guideAlways ? " active" : ""}`}
                onClick={() => onToggleGuideAlways(!char.guideAlways)}
              >
                {locale === "en" ? "Arrow in normal mode" : "Flèche en normal"}: {char.guideAlways ? "ON" : "OFF"}
              </button>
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
            <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
              <button
                type="button"
                className={`btn${char.pin === selected.id ? " btn-accent" : ""}`}
                onClick={() => onPinGoal(char.pin === selected.id ? undefined : selected.id)}
              >
                {char.pin === selected.id
                  ? locale === "en" ? "Pinned" : "Épinglé"
                  : locale === "en" ? "Pin goal" : "Épingler"}
              </button>
              {previewAlt && (
                <button type="button" className="btn" onClick={() => setPreviewAltId(null)}>
                  {locale === "en" ? "Back to main route" : "Retour à la route"}
                </button>
              )}
            </div>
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
