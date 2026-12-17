readonly MPI_CORES=8

cd perfusion
# cp -R ../bloodflow/DataFiles/DefaultPatient/ "./patient_0/"

echo "making bloodflow files"
python3 ../bloodflow/Blood_Flow_1D/GenerateBloodflowFiles.py "./patient_0/"
python3 convert_msh2hdf5.py "./patient_0/bf_sim/clustered_mesh.msh"  "./patient_0/bf_sim/clustered_mesh"

# remove existing results if present
if [ -e "./patient_0/perfusion_only" ] 
then 
    rm -rf "./patient_0/perfusion_only"
fi
mkdir -p "./patient_0/perfusion_only"

# make permeability folder if not already there
if [ ! -e "./patient_0/permeability" ]
then 
    mkdir -p "./patient_0/permeability"
fi

# check for precomputed permeability tensor
if [ -e "./patient_0/permeability/K1_form.h5" ]
then 
    echo "The permeability tensor form has been computed already"
else
    echo "The permeability tensor form will be computed"
    mpirun -n "$MPI_CORES" python3 permeability_initialiser.py
fi

python3 BC_creator.py
mpirun -n "$MPI_CORES" python3 basic_flow_solver_solExport.py