//! The rules every colour keeps (ADR-0191).
//!
//! **The hue fence.** On 28 Nov 2026 the owner rejected a drawing's purple
//! accents and lilac as *"ai slop pro max"*, and the rule since is no purple,
//! violet, indigo or lilac anywhere in Saekhi (`rule-no-purple`). Written as
//! a number: a colour whose OKLCH hue is from [`FENCE_FROM`] to [`FENCE_TO`]
//! degrees with chroma of at least [`FENCE_CHROMA`] fails. Greys and the
//! near-greys of warm paper have too little chroma to carry a hue, so they
//! pass whatever their angle.
//!
//! **Contrast.** WCAG 2's ratio of relative luminances, the measure Android's
//! accessibility scanner and the prototype's checks both use.
//!
//! OKLCH is Björn Ottosson's OKLab (2020) in polar form: sRGB is made
//! linear, mixed to LMS, cube-rooted and mixed again. The matrices are his.

use super::paper::Argb;

/// Where the fence starts, in degrees of OKLCH hue: indigo.
pub const FENCE_FROM: f64 = 262.0;
/// Where it ends: the last of magenta's lilacs.
pub const FENCE_TO: f64 = 335.0;
/// The chroma at which a hue counts. Below it a colour reads as grey.
pub const FENCE_CHROMA: f64 = 0.04;

/// A colour in OKLCH.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Oklch {
    /// Lightness, 0 to 1.
    pub l: f64,
    /// Chroma, from 0 (grey) up; sRGB tops out near 0.37.
    pub c: f64,
    /// Hue in degrees, 0 to 360.
    pub h: f64,
}

fn channel(argb: Argb, shift: u32) -> f64 {
    f64::from((argb >> shift) & 0xFF) / 255.0
}

/// One sRGB channel made linear.
fn linear(v: f64) -> f64 {
    if v <= 0.04045 {
        v / 12.92
    } else {
        ((v + 0.055) / 1.055).powf(2.4)
    }
}

/// A colour's OKLCH. Alpha is ignored: the fence and contrast judge the
/// colour itself.
pub fn oklch(argb: Argb) -> Oklch {
    let r = linear(channel(argb, 16));
    let g = linear(channel(argb, 8));
    let b = linear(channel(argb, 0));
    let l = 0.412_221_470_8 * r + 0.536_332_536_3 * g + 0.051_445_992_9 * b;
    let m = 0.211_903_498_2 * r + 0.680_699_545_1 * g + 0.107_396_956_6 * b;
    let s = 0.088_302_461_9 * r + 0.281_718_837_6 * g + 0.629_978_700_5 * b;
    let (l, m, s) = (l.cbrt(), m.cbrt(), s.cbrt());
    let ok_l = 0.210_454_255_3 * l + 0.793_617_785_0 * m - 0.004_072_046_8 * s;
    let ok_a = 1.977_998_495_1 * l - 2.428_592_205_0 * m + 0.450_593_709_9 * s;
    let ok_b = 0.025_904_037_1 * l + 0.782_771_766_2 * m - 0.808_675_766_0 * s;
    let c = (ok_a * ok_a + ok_b * ok_b).sqrt();
    let h = ok_b.atan2(ok_a).to_degrees().rem_euclid(360.0);
    Oklch { l: ok_l, c, h }
}

/// Whether a colour stays out of the fence.
pub fn passes_fence(argb: Argb) -> bool {
    let o = oklch(argb);
    !(o.c >= FENCE_CHROMA && o.h >= FENCE_FROM && o.h <= FENCE_TO)
}

/// WCAG 2 relative luminance.
fn luminance(argb: Argb) -> f64 {
    0.2126 * linear(channel(argb, 16))
        + 0.7152 * linear(channel(argb, 8))
        + 0.0722 * linear(channel(argb, 0))
}

/// The contrast ratio of two opaque colours, from 1 to 21.
pub fn contrast(a: Argb, b: Argb) -> f64 {
    let (x, y) = (luminance(a), luminance(b));
    let (hi, lo) = if x > y { (x, y) } else { (y, x) };
    (hi + 0.05) / (lo + 0.05)
}

#[cfg(test)]
mod tests {
    use super::super::paper::{fill_of, Colours, Fill, DARK, LIGHT};
    use super::*;
    use crate::day::BlockKind;

    fn named(c: &Colours) -> Vec<(&'static str, Argb)> {
        vec![
            ("ground", c.ground),
            ("sheet", c.sheet),
            ("sunk", c.sunk),
            ("hairline", c.hairline),
            ("rule", c.rule),
            ("ink", c.ink),
            ("ink_soft", c.ink_soft),
            ("ink_faint", c.ink_faint),
            ("on_ink", c.on_ink),
            ("press", c.press),
            ("scrim", c.scrim),
            ("class", c.class),
            ("study", c.study),
            ("exercise", c.exercise),
            ("personal", c.personal),
            ("deadline", c.deadline),
        ]
    }

    fn themes() -> [(&'static str, Colours); 2] {
        [("light", LIGHT), ("dark", DARK)]
    }

    #[test]
    fn every_colour_in_both_themes_stays_out_of_the_hue_fence() {
        for (theme, c) in themes() {
            for (name, argb) in named(&c) {
                let o = oklch(argb);
                assert!(
                    passes_fence(argb),
                    "{theme} {name} #{argb:08X} is hue {:.0} at chroma {:.3}",
                    o.h,
                    o.c
                );
            }
        }
    }

    #[test]
    fn the_fence_refuses_the_purples_ai_tools_reach_for_and_the_old_action_blue() {
        // Tailwind's indigo, violet and purple (the research of 28 Nov), a
        // lilac, and the action blue the old look used (ADR-0118).
        for argb in [0xFF6366F1, 0xFF8B5CF6, 0xFFA855F7, 0xFFC8A2C8, 0xFF3451C7] {
            assert!(!passes_fence(argb), "#{argb:08X} should be fenced: {:?}", oklch(argb));
        }
    }

    #[test]
    fn greys_pass_the_fence_whatever_their_angle() {
        for argb in [0xFF808080, 0xFF8A8890, 0xFFFFFFFF, 0xFF000000] {
            assert!(passes_fence(argb), "#{argb:08X}: {:?}", oklch(argb));
        }
    }

    #[test]
    fn the_soft_blue_of_a_class_sits_below_the_fence() {
        let o = oklch(LIGHT.class);
        assert!(o.h < FENCE_FROM, "class hue {:.1}", o.h);
    }

    #[test]
    fn oklch_matches_the_published_values_for_white_and_srgb_red() {
        let white = oklch(0xFFFFFFFF);
        assert!((white.l - 1.0).abs() < 1e-3 && white.c < 1e-3, "{white:?}");
        // OKLCH of #FF0000 is about 0.628, 0.258, 29.2 (CSS Color 4).
        let red = oklch(0xFFFF0000);
        assert!((red.l - 0.628).abs() < 2e-3, "{red:?}");
        assert!((red.c - 0.258).abs() < 2e-3, "{red:?}");
        assert!((red.h - 29.2).abs() < 0.5, "{red:?}");
    }

    #[test]
    fn black_on_white_is_twenty_one_to_one() {
        assert!((contrast(0xFF000000, 0xFFFFFFFF) - 21.0).abs() < 1e-9);
        assert!((contrast(0xFFFFFFFF, 0xFF000000) - 21.0).abs() < 1e-9);
    }

    #[test]
    fn ink_reads_at_seven_to_one_on_the_page_a_sheet_and_every_fill() {
        for (theme, c) in themes() {
            for (name, under) in [("ground", c.ground), ("sheet", c.sheet)]
                .into_iter()
                .chain(Fill::ALL.map(|f| (f.name(), c.fill(f))))
            {
                let r = contrast(c.ink, under);
                assert!(r >= 7.0, "{theme}: ink on {name} is {r:.2}:1");
            }
        }
    }

    #[test]
    fn soft_ink_reads_at_four_and_a_half_to_one_on_every_surface() {
        for (theme, c) in themes() {
            for (name, under) in [("ground", c.ground), ("sheet", c.sheet), ("sunk", c.sunk)]
                .into_iter()
                .chain(Fill::ALL.map(|f| (f.name(), c.fill(f))))
            {
                let r = contrast(c.ink_soft, under);
                assert!(r >= 4.5, "{theme}: soft ink on {name} is {r:.2}:1");
            }
        }
    }

    #[test]
    fn faint_ink_reads_at_four_and_a_half_to_one_on_the_page_and_a_sheet() {
        for (theme, c) in themes() {
            for (name, under) in [("ground", c.ground), ("sheet", c.sheet)] {
                let r = contrast(c.ink_faint, under);
                assert!(r >= 4.5, "{theme}: faint ink on {name} is {r:.2}:1");
            }
        }
    }

    #[test]
    fn faint_ink_is_never_used_on_a_fill_because_it_falls_short_there() {
        // Why a sub-line on a Pastel fill is set in soft ink (the drawing's
        // contrast fix): faint ink is under 4.5:1 on at least one light fill.
        let worst = Fill::ALL
            .map(|f| contrast(LIGHT.ink_faint, LIGHT.fill(f)))
            .into_iter()
            .fold(f64::MAX, f64::min);
        assert!(
            worst < 4.5,
            "faint ink now reads on every fill ({worst:.2}:1); the fix may be dropped"
        );
    }

    #[test]
    fn words_on_a_filled_button_read_at_seven_to_one() {
        for (theme, c) in themes() {
            let r = contrast(c.on_ink, c.ink);
            assert!(r >= 7.0, "{theme}: on-ink is {r:.2}:1");
        }
    }

    #[test]
    fn a_task_due_today_reads_as_a_deadline_and_rest_sits_plain() {
        assert_eq!(fill_of(BlockKind::Task, true), Some(Fill::Deadline));
        assert_eq!(fill_of(BlockKind::Task, false), Some(Fill::Personal));
        assert_eq!(fill_of(BlockKind::Class, false), Some(Fill::Class));
        assert_eq!(fill_of(BlockKind::Review, false), Some(Fill::Study));
        assert_eq!(fill_of(BlockKind::Practice, false), Some(Fill::Study));
        assert_eq!(fill_of(BlockKind::Exercise, false), Some(Fill::Exercise));
        assert_eq!(fill_of(BlockKind::Rest, false), None);
        assert_eq!(fill_of(BlockKind::Break, true), None);
    }

    #[test]
    fn every_fill_has_a_word_so_colour_is_never_the_only_signal() {
        for f in Fill::ALL {
            assert!(!f.word().is_empty() && !f.name().is_empty());
        }
    }
}
