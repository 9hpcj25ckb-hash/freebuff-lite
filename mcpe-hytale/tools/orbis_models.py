"""Orbis Grove - entity model specs (shim: orbis_models_a.py + orbis_models_b.py).

orbis_art.py imports build_entity_specs from this module.
"""
from orbis_models_a import *  # noqa: F401,F403
from orbis_models_a import R, HUM_BONES, HUM_PIVOTS, humanoid_cubes, acc, _tusks, _base_specs, build_entity_specs  # noqa: F401
from orbis_models_b import _add_v13  # noqa: F401
