PYTHON ?= python3
LAKE ?= lake
.PHONY: check test experiments pdf formal verify clean horizons packed widths
check: test
	$(PYTHON) scripts/check_research.py
	$(PYTHON) scripts/check_review_packet.py
	$(PYTHON) experiments/obdd_residuals.py --check
	$(PYTHON) experiments/graph_order_widths.py --check
	$(PYTHON) experiments/matching_certificates.py --check
	$(PYTHON) experiments/xor_periods.py --check
	$(MAKE) horizons
	$(MAKE) packed
	$(MAKE) widths
widths:
	$(PYTHON) research/exploratory/grid_width/replay.py --check
packed:
	$(PYTHON) research/exploratory/packed_state/replay.py --check
horizons:
	$(PYTHON) research/exploratory/grid_horizons/replay.py --check
test:
	$(PYTHON) -m unittest discover -s tests -v
	$(PYTHON) -m unittest discover -s research/exploratory/grid_delta -v
	$(PYTHON) -m unittest discover -s research/exploratory/packed_state -v
experiments:
	$(PYTHON) experiments/obdd_residuals.py
	$(PYTHON) experiments/graph_order_widths.py
	$(PYTHON) experiments/matching_certificates.py
	$(PYTHON) research/exploratory/grid_delta/grid_delta.py --write
	$(PYTHON) experiments/xor_periods.py
	$(PYTHON) research/exploratory/grid_horizons/replay.py --write
	$(PYTHON) research/exploratory/packed_state/replay.py --write
	$(PYTHON) research/exploratory/grid_width/replay.py --write
pdf:
	$(PYTHON) scripts/build_paper.py
formal:
	$(PYTHON) scripts/check_formal.py --lake "$(LAKE)"
verify: check pdf formal
	$(PYTHON) scripts/check_tex_log.py
clean:
	$(PYTHON) -c "import shutil; shutil.rmtree('build', ignore_errors=True)"
