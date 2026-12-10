class_name TutorialKeycaps
extends RefCounted

## Converts readable key/mouse tokens like [E] or [LMB] into inline keycap BBCode images.

const _KEY_DIR: String = "res://assets/textures/ui/tutorial/keys/"

const _TOKENS: Dictionary = {
	"[E]": {"file": "key_e.svg", "w": 26.0, "h": 24.0},
	"[F]": {"file": "key_f.svg", "w": 26.0, "h": 24.0},
	"[Q]": {"file": "key_q.svg", "w": 26.0, "h": 24.0},
	"[V]": {"file": "key_v.svg", "w": 26.0, "h": 24.0},
	"[A]": {"file": "key_a.svg", "w": 26.0, "h": 24.0},
	"[D]": {"file": "key_d.svg", "w": 26.0, "h": 24.0},
	"[1]": {"file": "key_1.svg", "w": 26.0, "h": 24.0},
	"[2]": {"file": "key_2.svg", "w": 26.0, "h": 24.0},
	"[3]": {"file": "key_3.svg", "w": 26.0, "h": 24.0},
	"[4]": {"file": "key_4.svg", "w": 26.0, "h": 24.0},
	"[1–4]": {"file": "key_1_4.svg", "w": 38.0, "h": 24.0},
	"[1-4]": {"file": "key_1_4.svg", "w": 38.0, "h": 24.0},
	"[TAB]": {"file": "key_tab.svg", "w": 42.0, "h": 24.0},
	"[SPACE]": {"file": "key_space.svg", "w": 58.0, "h": 24.0},
	"[ENTER]": {"file": "key_enter.svg", "w": 56.0, "h": 24.0},
	"[F1]": {"file": "key_f1.svg", "w": 32.0, "h": 24.0},
	"[LMB]": {"file": "mouse_lmb.svg", "w": 22.0, "h": 26.0, "scale": 1.1},
	"[RMB]": {"file": "mouse_rmb.svg", "w": 22.0, "h": 26.0, "scale": 1.1},
}


## Replaces key tokens in BBCode text with scaled inline keycap and mouse icons.
static func format_bbcode(raw: String, key_height: int = 18) -> String:
	var result: String = raw
	for token: String in _TOKENS:
		var bold_wrapped: String = "[b]%s[/b]" % token
		if result.contains(bold_wrapped):
			result = result.replace(bold_wrapped, token)
		if result.contains(token):
			result = result.replace(token, _build_img_tag(_TOKENS[token], key_height))
	return result


## Escapes raw plain text for RichTextLabel while keeping keycap tokens active.
static func format_plain_with_keys(raw: String, key_height: int = 18) -> String:
	var safe: String = raw.replace("[lb]", "[")
	return format_bbcode(safe, key_height)


static func _build_img_tag(spec: Dictionary, key_height: int) -> String:
	var h_scale: float = float(spec.get("scale", 1.0))
	var target_h: int = maxi(12, roundi(float(key_height) * h_scale))
	var target_w: int = maxi(12, roundi(float(target_h) * float(spec["w"]) / float(spec["h"])))
	return "[img=%dx%d,valign=center]%s%s[/img]" % [target_w, target_h, _KEY_DIR, String(spec["file"])]
