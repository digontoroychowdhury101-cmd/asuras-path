"""Stands in for flash_attn on Colab (building it takes most of an hour): the same attention through PyTorch's own scaled_dot_product_attention.
Only what UniRig's skin model calls. Layer names are the checkpoint's, so a wrong one stops the strict load."""
import torch
from torch import nn
from torch.nn.functional import scaled_dot_product_attention as attend


class MHA(nn.Module):
    def __init__(self, embed_dim, num_heads, cross_attn=False, **_):
        super().__init__(); assert cross_attn; self.h = num_heads
        self.Wq, self.Wkv, self.out_proj = nn.Linear(embed_dim, embed_dim), nn.Linear(embed_dim, 2 * embed_dim), nn.Linear(embed_dim, embed_dim)

    def forward(self, x, x_kv=None):
        split = lambda t: t.reshape(*t.shape[:2], self.h, -1).transpose(1, 2)
        k, v = self.Wkv(x_kv).chunk(2, -1); return self.out_proj(attend(split(self.Wq(x)), split(k), split(v)).transpose(1, 2).flatten(2))


def flash_attn_varlen_qkvpacked_func(qkv, cu_seqlens, max_seqlen=None, dropout_p=0.0, softmax_scale=None, **_):
    out = []
    for part in torch.split(qkv, (cu_seqlens[1:] - cu_seqlens[:-1]).tolist()): q, k, v = part.permute(1, 2, 0, 3); out.append(attend(q[None], k[None], v[None], scale=softmax_scale)[0].transpose(0, 1))
    return torch.cat(out)
