"""Save the raw nodal pressure solution (before any averaging/projection).

Writes <prefix>.rank<N>.npz, one per MPI process. Supports P1 and P2 pressure.
"""
import numpy as np
from dolfin import MPI

# FEniCS (UFC) local dof order -> VTK node order
ORDER = {1: [0, 1, 2, 3],
         2: [0, 1, 2, 3, 9, 6, 8, 7, 5, 4]}
EDGES = [(0, 1), (1, 2), (0, 2), (0, 3), (1, 3), (2, 3)]   # VTK mid-edge nodes


def _cell_values(f, n_cells):
    """(n_cells, dofs_per_cell) values and matching local dof numbers."""
    dofmap = f.function_space().dofmap()
    dofs = np.array([dofmap.cell_dofs(c) for c in range(n_cells)])
    local, inverse = np.unique(dofs, return_inverse=True)
    l2g = np.asarray(dofmap.tabulate_local_to_global_dofs())
    values = f.vector().gather(l2g[local].astype(np.intc))   # works for ghost dofs
    inverse = inverse.reshape(dofs.shape)
    return values[inverse], inverse


def export_solution(prefix, mesh, p, subdomains, beta12, beta23):
    n_cells = mesh.num_cells()
    n_comp = p.function_space().num_sub_spaces() or 1
    comps = [p.sub(i, deepcopy=True) for i in range(n_comp)] if n_comp > 1 else [p]
    degree = comps[0].function_space().ufl_element().degree()
    if degree not in ORDER:
        raise ValueError("export_solution supports pressure degree 1 or 2 only")

    vert = mesh.coordinates()[mesh.cells()]                  # (nc, 4, 3)
    xyz = vert
    if degree == 2:
        mid = np.stack([0.5 * (vert[:, a] + vert[:, b]) for a, b in EDGES], axis=1)
        xyz = np.concatenate([vert, mid], axis=1)

    data = {}
    for i, comp in enumerate(comps):
        values, inverse = _cell_values(comp, n_cells)
        if i == 0:
            conn = inverse[:, ORDER[degree]]
            points = np.zeros((conn.max() + 1, 3))
            points[conn] = xyz
        nodal = np.zeros(len(points))
        nodal[conn] = values[:, ORDER[degree]]
        data["p%d" % (i + 1)] = nodal

    data["beta12"] = _cell_values(beta12, n_cells)[0][:, 0]
    data["beta23"] = _cell_values(beta23, n_cells)[0][:, 0]
    np.savez("%s.rank%d.npz" % (prefix, MPI.comm_world.Get_rank()),
             points=points, cells=conn, material=subdomains.array()[:n_cells], **data)
