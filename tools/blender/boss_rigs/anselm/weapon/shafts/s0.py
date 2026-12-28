"""trial: dark wood and one collar, only to show how an idea is written"""
import numpy as np
NAME = "0 trial"


def make(k):
    figure, grain, fine = k.noise(.5, .03), k.noise(.10, .004), k.noise(.03, .0016)
    k.color = np.array([.17, .11, .075]) * (1 + .22 * figure + .16 * grain + .10 * fine)[..., None]; k.height += .0006 * grain + .0004 * fine; k.rough = .55 + .06 * grain
    skin = np.clip(.9 + .5 * k.noise(.12, .05) + .35 * k.noise(.03, .012), 0, 1)                                        # lacquer, worn through in islands
    skin = np.clip((skin - .45) * 6, 0, 1); k.paint(skin, np.array([.045, .038, .036]) * (1 + .1 * figure)[..., None], .28 + .05 * fine); k.height += .0012 * skin
    k.ring(.30, .06, .013); m = k.band(.30, .06); cut = m * np.clip(np.cos(k.ang * 24) * 6, 0, 1) * k.band(.30, .035)
    k.height += -.004 * cut; k.paint(m, np.array([.42, .30, .17]) * (1 - .6 * cut + .10 * k.noise(.02, .02))[..., None], .42 + .2 * cut, 1.); k.paint(k.band(.30, .072, .02) - m, np.array([.02, .017, .015]), .8)
