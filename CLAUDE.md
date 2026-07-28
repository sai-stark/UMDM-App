# CDOT UMDM

End-user companion app for C-DoT employees on company-managed devices.
Flutter monorepo (Melos): `packages/` holds the layers, `apps/` composes them.

## Design context

**Full context lives in [`.impeccable.md`](.impeccable.md) — read it before any
UI work.** Design skills (`/frontend-design`, `/adapt`, `/critique`, …) load it
automatically. The essentials:

- **Feel: calm reassurance.** Quiet by default; colour and emphasis are spent
  only where something is genuinely wrong. Not a neon "security product".
- **Two dialects, kept apart.** *Dossier* (`common/widgets/dossier.dart`) is the
  report language for read-only record screens — what the device *is*.
  *Briefing* (`home/widgets/briefing.dart`) is Home only — what *you* must do.
  A device vital is an instrument reading on Device, and only becomes a Home
  item once it crosses a threshold someone can act on.
- **Never say the same thing twice.** If a fact already lives on another screen,
  don't repeat it — or change its job when you do.
- **Honest data or no data.** Omit what the backend didn't send, label stale
  data as stale, never fabricate a value or a denominator.
- **Adapt, don't scale.** Rethink composition per `AppBreakpoints` window class;
  never hide functionality on small screens.
- **Typography is Inter, deliberately.** `/frontend-design` says to avoid Inter;
  that guidance is overridden here (legibility on dense screens + Devanagari
  fallback consistency). Don't propose replacing it.

Use `cdot_design_system` tokens and widgets — never raw Material widgets or raw
values. Feature packages depend on the design system; never the reverse.

## Accessibility (requirement, not aspiration)

WCAG 2.1 AA + GIGW — this is a government deployment. Contrast ≥ 4.5:1 (3:1 for
large text and UI boundaries) **in both light and dark**, touch targets ≥ 48dp,
reduce-motion honoured, semantics labels on every control, no colour-only state.

## Localisation

English and Hindi both ship. All user-facing copy goes through `cdot_l10n` ARB
files (`packages/cdot_l10n/lib/arb/`); run `melos run gen_l10n` after editing.
Layouts must survive Devanagari's taller line boxes and longer strings.
