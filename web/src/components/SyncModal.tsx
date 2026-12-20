import { useEffect, useRef, useState } from "react";
import type { CharacterState, Locale } from "../types";
import { dict } from "../lib/i18n";
import { decodeChillaxState, encodeChillaxState } from "../lib/codec";
import { parseChillaxSavedVariables } from "../lib/luaParser";
import { activeSpec, specLabel } from "../lib/gearAdvisor";

interface Props {
  activeChar: CharacterState;
  locale: Locale;
  onClose: () => void;
  onImportChars: (chars: CharacterState[]) => void;
  onResetDemo: () => void;
  onNotify: (msg: string) => void;
}

export function SyncModal({ activeChar, locale, onClose, onImportChars, onResetDemo, onNotify }: Props) {
  const t = dict(locale);
  const [mode, setMode] = useState<"import" | "export">("import");
  const [paste, setPaste] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [drag, setDrag] = useState(false);
  const [copied, setCopied] = useState(false);
  const fileRef = useRef<HTMLInputElement>(null);

  const exportString = encodeChillaxState(activeChar);
  const doneStepsCount = Object.values(activeChar.etapes).filter((e) => e.done).length;
  const spec = activeSpec(activeChar);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);

  function handlePasteImport() {
    setError(null);
    try {
      const parsed = decodeChillaxState(paste);
      onImportChars([parsed]);
      onNotify(locale === "en" ? `Imported ${parsed.name}` : `${parsed.name} importé`);
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }

  async function handleFile(file: File | undefined) {
    if (!file) return;
    setError(null);
    try {
      const text = await file.text();
      const chars = parseChillaxSavedVariables(text);
      onImportChars(chars);
      onNotify(
        locale === "en"
          ? `Imported ${chars.length} character(s) from Chillax.lua`
          : `${chars.length} personnage(s) importé(s) depuis Chillax.lua`
      );
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }

  async function handleCopy() {
    try {
      await navigator.clipboard.writeText(exportString);
      setCopied(true);
      onNotify(locale === "en" ? "Export string copied" : "Chaîne CHILLAX1 copiée");
      setTimeout(() => setCopied(false), 1800);
    } catch {
      setError(
        locale === "en"
          ? "Automatic copy blocked — select the field manually."
          : "Copie automatique refusée : sélectionne le champ manuellement."
      );
    }
  }

  return (
    <div className="backdrop" onClick={onClose} role="dialog" aria-modal="true" aria-label={t.syncTitle}>
      <div className="modal" onClick={(e) => e.stopPropagation()}>
        <div className="brand-eyebrow">CHILLAX1 · BASE64 + JSON</div>
        <h2 className="detail-h">{t.syncTitle}</h2>
        <p className="detail-why">{t.syncDesc}</p>

        <div className="pill-row" style={{ marginBottom: 14 }}>
          <button
            type="button"
            className={`pill${mode === "import" ? " active" : ""}`}
            onClick={() => setMode("import")}
          >
            {locale === "en" ? "Import from game" : "Importer depuis le jeu"}
          </button>
          <button
            type="button"
            className={`pill${mode === "export" ? " active" : ""}`}
            onClick={() => setMode("export")}
          >
            {locale === "en" ? "Export to game (/chill import)" : "Exporter vers le jeu (/chill import)"}
          </button>
        </div>

        {mode === "import" ? (
          <>
            <textarea
              id="sync-import-text"
              name="sync-import-text"
              value={paste}
              onChange={(e) => setPaste(e.target.value)}
              placeholder={t.syncPastePlaceholder}
              aria-label={t.syncPastePlaceholder}
            />
            <div style={{ display: "flex", flexWrap: "wrap", gap: 8, marginTop: 10 }}>
              <button type="button" className="btn btn-accent" onClick={handlePasteImport} disabled={!paste.trim()}>
                {t.syncImportBtn}
              </button>
              <button type="button" className="btn" onClick={onResetDemo}>
                {t.resetDemo}
              </button>
            </div>

            <div
              className={`dropzone${drag ? " drag" : ""}`}
              onDragOver={(e) => {
                e.preventDefault();
                setDrag(true);
              }}
              onDragLeave={() => setDrag(false)}
              onDrop={(e) => {
                e.preventDefault();
                setDrag(false);
                void handleFile(e.dataTransfer.files[0]);
              }}
              onClick={() => fileRef.current?.click()}
            >
              <strong>{t.syncDropTitle}</strong>
              <div className="item-sub">{t.syncDropHint}</div>
              <input
                ref={fileRef}
                type="file"
                accept=".lua,.txt"
                hidden
                onChange={(e) => void handleFile(e.target.files?.[0])}
              />
            </div>
          </>
        ) : (
          <>
            <div className="card-accent" style={{ marginBottom: 12 }}>
              <div className="badge-accent">{activeChar.name} · {activeChar.class}</div>
              <div className="item-sub" style={{ marginTop: 6 }}>
                {locale === "en" ? "Spec" : "Spé"} : <strong>{specLabel(spec, locale)}</strong>
                {" · "}
                {locale === "en" ? "Steps checked" : "Étapes cochées"} : <strong>{doneStepsCount}</strong>
                {" · "}
                {locale === "en" ? "Pin" : "Épinglé"} : <strong>{activeChar.pin || (locale === "en" ? "Auto" : "Auto")}</strong>
                {" · "}
                {locale === "en" ? "Normal arrow" : "Flèche normale"} : <strong>{activeChar.guideAlways ? "ON" : "OFF"}</strong>
              </div>
            </div>
            <div className="section-h" style={{ marginTop: 6 }}>{t.syncExportTitle}</div>
            <textarea
              id="sync-export-text"
              name="sync-export-text"
              readOnly
              value={exportString}
              aria-label={t.syncExportTitle}
            />
          </>
        )}

        <div style={{ display: "flex", justifyContent: "space-between", marginTop: 14 }}>
          {mode === "export" ? (
            <button type="button" className="btn btn-accent" onClick={() => void handleCopy()}>
              {copied ? t.syncCopied : t.syncCopyBtn}
            </button>
          ) : (
            <span />
          )}
          <button type="button" className="btn" onClick={onClose}>
            {t.close}
          </button>
        </div>
        {error && <div className="error-bar">{error}</div>}
      </div>
    </div>
  );
}
