"""Colab side: fetch UniRig (MIT, pinned) and its skin model into a clean Python, give it Anselm's body and OUR joints, bring back only the weights.
Started by tools/blender_job.py inside Blender, which is used for nothing here but to get a machine with a graphics card."""
import os, shutil, subprocess, sys, time
from pathlib import Path
JOB = Path.cwd(); OUT = JOB / "out"; TOP = Path("/content/unirig_run"); PY = TOP / "env/bin/python"; PIN = "6793c6640ff01c8fb389f3993434124bb43d2933"
env = {k: v for k, v in os.environ.items() if not k.startswith(("PYTHON", "LD_", "BLENDER"))}; env.update(LD_LIBRARY_PATH="/usr/lib64-nvidia", PYOPENGL_PLATFORM="egl", HF_HUB_DISABLE_TELEMETRY="1", WANDB_MODE="disabled")
t0 = time.time()


def do(cmd, cwd=TOP, must=True):
    print("%.0f s $ %s" % (time.time() - t0, cmd[:160]), flush=True); r = subprocess.run(cmd, shell=True, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True); print(r.stdout[-6000 if r.returncode or "run.py" in cmd else -300:], flush=True)
    if must and r.returncode: sys.exit("failed: " + cmd[:100])


TOP.mkdir(); do("/usr/bin/python3 -m pip install -q uv && /usr/bin/python3 -m uv venv -q --python 3.11 env"); pip = "/usr/bin/python3 -m uv pip install -q --python %s " % PY
do(pip + "torch==2.5.1 torchvision==0.20.1 --index-url https://download.pytorch.org/whl/cu124")
do(pip + "torch_scatter torch_cluster -f https://data.pyg.org/whl/torch-2.5.1+cu124.html")
do(pip + "numpy==1.26.4 spconv-cu124==2.3.8 transformers==4.51.3 python-box einops omegaconf pytorch_lightning lightning addict timm fast-simplification trimesh open3d pyrender huggingface_hub wandb scipy tqdm pyyaml")
do("git clone -q https://github.com/VAST-AI-Research/UniRig repo && git -C repo checkout -q " + PIN); R = TOP / "repo"
(R / "flash_attn/modules").mkdir(parents=True); shutil.copy(JOB / "flash_attn_shim.py", R / "flash_attn/__init__.py"); (R / "flash_attn/modules/__init__.py").write_text(""); (R / "flash_attn/modules/mha.py").write_text("from flash_attn import MHA\n")
(R / "bpy.py").write_text("# only its file reader and FBX writer use Blender; the body comes as numbers here\n")
names = sorted(p.stem for p in JOB.glob("body_*.npz"))
for n in names:
    for k in range(4): d = R / ("tmp/%s_%d" % (n, k)); d.mkdir(parents=True); shutil.copy(JOB / (n + ".npz"), d / "raw_data.npz")
run = "%s run.py --task=configs/task/quick_inference_unirig_skin.yaml --seed=%%d --input=%s --output_dir=results --npz_dir=tmp --data_name=raw_data.npz" % (PY, ",".join("%s_%d.glb" % (n, k) for n in names for k in range(4)))
do(run % 1, R, False); found = list((R).rglob("predict_skin.npz"))
if not found: print("again with open3d in place of pyrender"); do("sed -i 's/backend: pyrender/backend: open3d/' configs/transform/inference_skin_transform.yaml", R); do(run % 1, R, False); found = list(R.rglob("predict_skin.npz"))
print(len(found), "results"); OUT.mkdir(exist_ok=True)
for f in found: shutil.copy(f, OUT / (f.parent.name + ".npz"))
do("nvidia-smi --query-gpu=name,memory.used --format=csv", must=False); print("%.0f s in all" % (time.time() - t0)); sys.stdout.flush()
