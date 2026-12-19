import { useRef, useState } from "react";
import type { CharacterState, Locale } from "../types";
import { dict } from "../lib/i18n";
import { decodeChillaxState, encodeChillaxState } from "../lib/codec";
import { parseChillaxSavedVariables } from "../lib/luaParser";

interface Props {
  activeChar: CharacterState;
  locale: Locale;
  onClose: () => void;
  onImportChars: (chars: CharacterState[]) => void;
  onResetDemo: () => void;
}

export function SyncModal({ activeChar, locale, onClose, onImportChars, onResetDemo }: Props) {
  const t = dict(locale);
  const [paste, setPaste] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [drag, setDrag] = useState(false);
  const [copied, setCopied] = useState(false);
  const fileRef = useRef<HTMLInputElement>(null);

  const exportString = encodeChillaxState(activeChar);

  function handlePasteImport() {
    setError(null);
    try {
      const parsed = decodeChillaxState(paste);
      onImportChars([parsed]);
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
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }

  async function handleCopy() {
    try {
      await navigator.clipboard.writeText(exportString);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      setError("Copie automatique refusée : sélectionne le champ manuellement.");
    }
  }

  return (
    <div className="backdrop" onClick={onClose} role="dialog" aria-modal="true" aria-label={t.syncTitle}>
      <div className="modal" onClick={(e) => e.stopPropagation()}>
        <div className="brand-eyebrow">CHILLAX1</div>
        <h2 className="detail-h">{t.syncTitle}</h2>
        <p className="detail-why">{t.syncDesc}</p>

        <textarea
          value={paste}
          onChange={(e) => setPaste(e.target.value)}
          placeholder={t.syncPastePlaceholder}
          aria-label={t.syncPastePlaceholder}
        />
        <div style={{ display: "flex", gap: 8, marginTop: 8 }}>
          <button type="button" className="btn btn-gold" onClick={handlePasteImport} disabled={!paste.trim()}>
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

        <div className="section-h">{t.syncExportTitle}</div>
        <textarea readOnly value={exportString} aria-label={t.syncExportTitle} />
        <div style={{ display: "flex", justifyContent: "space-between", marginTop: 10 }}>
          <button type="button" className="btn" onClick={() => void handleCopy()}>
            {copied ? t.syncCopied : t.syncCopyBtn}
          </button>
          <button type="button" className="btn" onClick={onClose}>
            {t.close}
          </button>
        </div>
        {error && <div className="error-bar">{error}</div>}
      </div>
    </div>
  );
}
