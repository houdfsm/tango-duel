"""Where every hand starts and what it has to do. Seen from the weapon: barrel towards -Z, +X right, +Y up."""


def jobs(id, h):
	if id == "gear":
		return {"kit": dict(hand="L", shape="gear_medkit", at=[-0.07, -0.02, 0.0], f=[0.55, 0.1, -0.8], t=[0, 1, 0.1], elbow=[-0.25, -0.2, 0.22]),
			"shell": dict(hand="L", shape="shell_shot", at=[-0.012, -0.03, 0.045], f=[0.65, 0.35, -0.67], t=[-0.35, 0.93, 0.1], elbow=[-0.2, -0.26, 0.2], bend=0.9, pinch=[0, 0, 0.010])}
	left = h["left"]; mag = h["mag_hold"]
	trigger = {"ak47": [0, 0.046, -0.058], "m4a1": [0, 0.033, -0.056], "mp5": [0, 0.033, -0.066], "mac10": [0, 0.025, -0.038], "shotgun": [0, -0.009, -0.085], "m700": [0, 0.004, -0.108],
		"m14": [0, 0.003, -0.108], "rpg7": [0, 0.046, -0.037], "m1911": [0, 0.036, -0.058], "deagle": [0, 0.022, -0.050]}.get(id)
	stock = id in ("shotgun", "m700", "m14"); pistol = id in ("m1911", "deagle"); r = {}
	if id in ("knife", "katana"):
		at = [0, 0, 0.012] if id == "knife" else [0, 0.004, -0.055]
		r["R"] = dict(at=at, f=[-0.1, -0.9, -0.35], t=[0.0, -0.2, -1.0], thick=0.030, elbow=[0.06, 0.05, 0.30], bend=0.9, thumb=[0.3, 0, 0])
		if id == "katana": r["L"] = dict(at=[0, -0.018, 0.072], f=[0.1, -0.9, -0.35], t=[0.0, -0.2, -1.0], thick=0.030, elbow=[-0.27, -0.03, 0.24], bend=0.9, thumb=[0.3, 0, 0], after=["R"])
		return r
	slope = {"ak47": 0.5, "m4a1": 0.6, "mp5": 0.45, "mac10": 0.0, "rpg7": 0.0, "m1911": 0.3, "deagle": 0.2}.get(id, 0.0)
	if stock:
		at = {"shotgun": [0, 0.008, -0.005], "m700": [0, 0.012, -0.035], "m14": [0, 0.012, -0.035]}[id]
		r["R"] = dict(at=at, f=[0.25, -0.62, -0.72], t=[-0.1, 0.72, -0.62], thick=0.036, elbow=[0.20, -0.15, 0.21], bend=0.75, trigger=trigger, thumb=[0.3, 0.0, 0.0])
	else:
		at = {"ak47": [0, 0.012, -0.006], "m4a1": [0, 0.004, -0.004], "mp5": [0, 0.012, -0.004], "mac10": [0, 0.005, 0.004], "rpg7": [0, 0.012, -0.004], "m1911": [0, 0.012, 0.002], "deagle": [0, -0.004, 0.004]}[id]
		r["R"] = dict(at=at, f=[0.45, -slope * 0.9, -0.9], t=[0, 1, -slope], thick=0.030, elbow=[0.13, -0.17, 0.21], bend=0.65, trigger=trigger, side=[-1, 0, 0, 0.012])
	if pistol or id == "mac10":          # the second hand closes around the first one, both thumbs point ahead
		if pistol: r["R"]["thumbtip"] = {"m1911": [-0.016, 0.054, -0.034], "deagle": [-0.024, 0.040, -0.010]}[id]
		r["L"] = dict(at=[-0.018, -0.012, -0.014] if pistol else [-0.020, -0.022, -0.016], f=[0.62, -0.10, -0.75], t=[-0.05, 1, -0.2], thick=0.034, elbow=[-0.22, -0.25, 0.08], after=["R"], bend=0.75, side=[-1, 0, 0, 0.014], fold=1.35)
		if pistol: r["L"]["thumbtip"] = {"m1911": [-0.020, 0.040, -0.066], "deagle": [-0.026, 0.028, -0.052]}[id]
	else:
		r["L"] = dict(at=left, f=[0.66, 0.12, -0.74], t=[-0.74, 0.1, -0.66], thick=0.030, back=0.075, elbow=[-0.2, -0.19, 0.0] if id == "rpg7" else [-0.19, -0.11, left[2] + 0.23], bend=0.7)
	if id not in ("shotgun", "m700", "rpg7"):
		r["M"] = dict(hand="L", at=mag, f=[0.75, 0.15, -0.62], t=[-0.1, 1.0, 0.1], thick=0.032, elbow=[-0.2, -0.25, mag[2] + 0.2], bend=0.8, of=("mag",))
		if id == "m1911": r["M"].update(shape="deagle", at=[0, -0.09, 0.02], shift=[0, 0.01, -0.02])          # its own magazine is only half a model
	if id == "rpg7": r["M"] = dict(r["L"], hand="L", at=[0, 0.066, -0.30], elbow=[-0.22, -0.16, -0.08], thick=0.045)          # the rocket
	if id == "m700": r["M"] = dict(r["L"], hand="L", at=[0, 0.012, -0.20], elbow=[-0.21, -0.16, 0.03])          # the lid under the cartridges
	# the handle that loads the first round: over the top, or from the left where the handle is on that side
	over = dict(f=[0.90, -0.25, -0.35], t=[0.35, 0.1, 0.93], elbow=[-0.26, -0.02, 0.02]); beside = dict(f=[0.60, 0.25, -0.75], t=[-0.15, 0.95, 0.2], elbow=[-0.24, -0.12, -0.02])
	knob = {"ak47": ([0.043, 0.107, -0.196], [-0.020, 0.150, -0.185], over), "mp5": ([-0.028, 0.144, -0.285], [-0.060, 0.125, -0.255], beside), "mac10": ([0, 0.094, -0.012], [-0.045, 0.135, 0.0], over), "m14": ([-0.039, 0.066, -0.223], [-0.075, 0.050, -0.190], beside)}.get(id)
	if knob: r["K"] = dict(knob[2], hand="L", at=knob[1], thick=0.0, back=0.075, bend=0.9, pinch=knob[0])
	if id == "m4a1": r["K"] = dict(hand="L", at=[-0.026, 0.060, -0.060], f=[0.12, 0.42, -0.90], t=[0.0, 0.90, 0.42], thick=0.022, back=0.075, elbow=[-0.17, -0.20, 0.17], bend=0.12,          # a slap on the bolt catch
		flat=[0.07, 0.16, 0.24, 0.14, 0.0, 0.12, 0.26, 0.15, -0.05, 0.16, 0.30, 0.18, -0.13, 0.24, 0.34, 0.2, -0.30, 0.10, 0.05, 0.10, 0.15])
	if id == "m700": r["B"] = dict(hand="R", at=[0.055, 0.030, -0.075], thick=0.0, back=0.075, f=[-0.30, -0.15, -0.94], t=[0.15, 0.95, -0.2], elbow=[0.22, -0.13, 0.20], bend=0.9, pinch=[0.036, 0.026, -0.110])
	if pistol:          # the slide is pulled back from above
		k = h["rack"]; r["K"] = dict(hand="L", at=[0, k[1] + 0.004, k[2]], f=[0.93, -0.1, -0.35], t=[0.35, 0.1, 0.93], thick=0.026, elbow=[-0.26, -0.02, 0.10], bend=0.9)
	return r
