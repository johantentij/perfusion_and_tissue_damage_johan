FROM continuumio/miniconda3

WORKDIR /app

COPY . ./
# Make RUN commands use `bash --login`:
SHELL ["/bin/bash", "--login", "-c"]

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y \
    gcc \
    g++ \
    libgl1 \
    libopenmpi-dev \
    wget

# Initialize conda in bash config files:
RUN conda init bash
RUN conda update -n base -c defaults conda -y

# Run setup_linux.sh
RUN chmod +x /app/setup_linux.sh && /bin/bash /app/setup_linux.sh
RUN export DIJITSO_CACHE_DIR=/patient/.cache

# Extra stuff from Lucia's personal dockerfile:

# Install .NET SDK 10 (has native arm64 support; msbuild not available on arm64 Debian)
RUN wget -q https://dot.net/v1/dotnet-install.sh -O /tmp/dotnet-install.sh && \
    bash /tmp/dotnet-install.sh --channel 10.0 --install-dir /usr/local/dotnet && \
    rm /tmp/dotnet-install.sh
ENV PATH="/usr/local/dotnet:${PATH}"
ENV DOTNET_ROOT=/usr/local/dotnet
ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

# Create SDK-style wrapper project (original .csproj is .NET Framework 4.5 format,
# not buildable on arm64 without mono's msbuild which is unavailable on this arch)
RUN printf '<Project Sdk="Microsoft.NET.Sdk">\n  <PropertyGroup>\n    <OutputType>Exe</OutputType>\n    <TargetFramework>net10.0</TargetFramework>\n    <AssemblyName>BloodflowModel</AssemblyName>\n    <AllowUnsafeBlocks>true</AllowUnsafeBlocks>\n  </PropertyGroup>\n  <ItemGroup>\n    <Compile Remove="VascularMesh.cs" />\n  </ItemGroup>\n</Project>\n' \
    > "/app/bloodflow/Pulsatile_Model/Blood Flow Model/BloodflowModel.csproj"

# Build pulsatile model as self-contained linux-arm64 native binary
RUN cd "/app/bloodflow/Pulsatile_Model/Blood Flow Model" && \
    /usr/local/dotnet/dotnet publish "BloodflowModel.csproj" -c Debug \
    -r linux-arm64 --self-contained true -o "bin/Debug/" && \
    mv "bin/Debug/BloodflowModel" "bin/Debug/BloodflowModel.exe" && \
    chmod +x "bin/Debug/BloodflowModel.exe"

# Create mono wrapper: BloodFlowSimulator.py calls ["mono", "exe", ...]; this wrapper
# runs the native binary directly so the Python code needs no changes
RUN printf '#!/bin/bash\nexec "$@"\n' > /usr/local/bin/mono && chmod +x /usr/local/bin/mono

ENTRYPOINT ["conda", "run", "--no-capture-output", "-n", "perfusion", "python3.9", "API.py"]

