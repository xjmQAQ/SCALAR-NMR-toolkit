# SCALAR NMR Toolkit

MATLAB software for reconstructing echo-planar spectroscopic imaging (EPSI) data from SCALAR NMR experiments. The toolkit accompanies the manuscript **SCALAR NMR spectroscopy: parallel extraction of coupling-network spectra in multifrequency selective NMR**.

SCALAR preselects multiple proton resonances and assigns them to different axial slices. After TOCSY mixing, the EPSI readout records the responses from those slices in a common echo train. The GUI reconstructs a spatial–spectral map and extracts a separate 1D spectrum by projecting the layers assigned to each coupling network.

## Platform and files

The processor reads Varian/Agilent VnmrJ `.fid` directories. Select the directory that contains the binary `fid` and the acquisition parameter file `procpar`. The GUI expects a SCALAR EPSI readout. The conventional ¹H spectra and grape-juice BPPSTE-DOSY acquisition in this repository are companion datasets and use their respective processing workflows.

The GUI and walkthrough below were tested in MATLAB R2024a. The core reconstruction uses standard MATLAB functions.

| Location | Contents |
|---|---|
| [`processing/epsi/`](processing/epsi/) | MATLAB GUI, Varian FID import and export, EPSI reconstruction, windowing, optimization, and projection. |
| [`acquisition/`](acquisition/) | Archived VnmrJ pulse-sequence source [`SEJ.c`](acquisition/SEJ.c) and [acquisition notes](acquisition/README.md). |
| [`raw/`](raw/) | Experimental FIDs grouped by sample, with a plain-text list of GUI settings in each sample folder. |
| [`processing/processed_data/`](processing/processed_data/) | Archived 2D SVGs, projection FIDs, magnitude matrices, and BPPSTE-DOSY fit results. |
| [`Figures/`](Figures/) | TIFF figures for the manuscript and Supporting Information. |

## How EPSI reconstruction works

1. **Read the Varian FID.** The reader extracts the selected acquisition block and pairs its real and imaginary words into a complex time trace. It uses the receiver spectral width `sw` from `procpar` to convert an optional receiver delay into a sample shift. The SCALAR data in this repository were sampled at 500 kHz, corresponding to a 2 µs complex dwell.
2. **Segment and stack the readout.** The decoder takes consecutive windows from the continuous trace and stacks them as rows. `step` sets the spacing between window starts and the polarity-specific offsets shift those starts. Rows of the same polarity form a matrix with echo index along one dimension and readout samples along the other.
3. **Reverse alternate rows and align the polarities.** Alternating gradient lobes traverse spatial frequency in opposite directions. Reversing the sample order of the even rows gives both polarities the same spatial-frequency orientation. The processor can correct readout shear and align the spatial profiles. For the combined readout, it matches the complex gain between polarities and forms a noise-weighted coherent sum.
4. **Apply a 2D Fourier transform.** The transform across the samples within each echo produces the spatial dimension F1. The transform across successive echoes of one polarity produces the spectral dimension F2. The implementation applies `fftshift` and transposes the result for display as F1 rows and F2 columns. `fn1` and `fn2` set the reconstruction grid. The GUI can display the magnitude or the phased real part of the complex spectrum.
5. **Project a slice range.** The GUI sums or averages selected F1 layers onto F2. Optional spatial weights taper the contributions of the selected layers. Optional F1/F2 time-domain windows act before the 2D transform, and a separate F2 time-domain window can be applied to the projection.

## Launch the GUI

Open [`EPSIProcessorGUI.m`](processing/epsi/EPSIProcessorGUI.m) in the MATLAB Editor and click **Run**. If MATLAB prompts you to locate the file on the MATLAB path, choose **Add to Path**. You can also start the GUI from the Command Window with the repository root as the current folder.

```matlab
addpath(fullfile(pwd, 'processing', 'epsi'));
EPSIProcessorGUI
```

Use **Browse** to select the input `.fid` folder, or drag the entire folder onto the EPSI Processor window. Choose an output directory if needed. Enter the settings for the selected sample, choose its block, and click **Process**. For the packaged glucose FIDs, use **Block 1**. The shimmed 190 ms FID contains the third block of the original array, and the offset-shim 130 ms FID contains the first. The grape BPPSTE acquisition retains all 15 gradient increments.

- [Organic mixture settings](raw/organic-mixture/PROCESSING_PARAMETERS.txt)
- [17β-Estradiol settings](raw/17beta-estradiol/PROCESSING_PARAMETERS.txt)
- [D-Glucose settings under both shim conditions](raw/glucose/PROCESSING_PARAMETERS.txt)
- [Grape juice settings](raw/grape-juice/PROCESSING_PARAMETERS.txt)

### Main window controls

| Control | Meaning |
|---|---|
| **Input fid**, **Output dir** | Select the Varian acquisition directory and the destination for exports and optimization reports. |
| **Block** | Select the acquisition block. This index is local to the selected FID directory. |
| **np1 total** | Enter the Varian `np1` setting for readout segmentation. In the manuscript notation, `np1 = 2Ni`, where `Ni` is the nominal number of complex samples per echo. |
| **np2** | Enter the acquisition's nominal bipolar-cycle count `N`, or the value used for a particular archived reconstruction. |
| **step** | Distance, in complex samples, between consecutive extraction-window starts in the raw trace. |
| **fn1**, **fn2** | Reconstructed grid sizes for the F1 spatial axis and the F2 spectral axis. |
| **Ta (us)** | Nominal interval in microseconds between echoes of opposite polarity. With the advanced gradient dead-time adjustment, the software sets the F2 width to `1 / (2 × (Ta + gradient dead time))`, with both times in seconds. |
| **Auto shear and F1 align** | Enable automatic shear correction and relative F1 alignment of the two readout polarities. |
| **Data** | Preview `+Ga`, `-Ga`, or the coherently combined `+Ga + -Ga` data. |
| **Spectrum**, **Auto phase**, **P0**, **F1 P1**, **F2 P1** | Choose magnitude or phase-sensitive display. For phase-sensitive display, the GUI supports automatic phase estimation and manual zero-order and first-order adjustments. |
| **Plot**, **Levels** | Use `contour` for a top-down map or `surf` for a 3D intensity surface. **Levels** controls the contour levels. The lower plot shows the F2 projection over all spatial layers. |

**Load preset** loads a matching built-in preset when one is available. The sample settings linked above can be entered directly for the supplied FIDs.

### Advanced Processing

| Control or action | Meaning |
|---|---|
| **FID shift (us)** | Shift the complex trace before segmentation. A positive value shifts it toward earlier indices. |
| **Grad dead (us)** | Add an interval to `Ta` when calculating the reconstructed F2 spectral width. |
| **+Ga offset**, **-Ga offset**, **Sum F1 shift** | Adjust the raw start position for each polarity, in samples, and apply an additional fractional F1-point shift to `+Ga` before the coherent sum. |
| **Data**, **Spectrum**, **Map plot**, **Levels** | Select the polarity and spectrum mode, view contours or an intensity image, and adjust contour levels. |
| **2D F1 window**, **2D F2 window** | Apply separable time-domain apodization. Options include None, Exponential, Gaussian, Cosine-bell, and Sinc. The parameter controls line broadening in Hz, the Gaussian width fraction, the cosine exponent, or the sinc scale, respectively. |
| **First layer**, **Last layer**, **All layers** | Set the inclusive projection range by entering the two layer numbers or dragging either solid red horizontal line on the 2D map. The 1D preview updates as you adjust the range. **All layers** resets the selection. |
| **Projection**, **Spatial window**, **Preserve mean weight** | Choose Sum or Mean, set the layer weights, and optionally normalize their mean to one. Spatial windows include Uniform, Hann, Hamming, Tukey, and Gaussian. |
| **Projection F2** | Apply a separate time-domain window to the 1D projection. The lower panel shows the plotted projection. |

**Diagnose +/-Ga** reports readout and alignment metrics. **Optimize +/-Ga** scans nearby `fn1` values and polarity offsets with the other readout settings fixed. It ranks candidates using measures of peak sharpness, separation, tails, and alignment, then applies the highest-scoring result from the scan. **Optimize 2D window** tests combinations of F1/F2 windows and parameters at the current reconstruction settings. Inspect the resulting maps and projections before choosing the settings for export.

| Export action | Output |
|---|---|
| **Export windowed 2D fid** | A reconstructed Varian-format 2D `.fid` directory and a MATLAB workspace. The 2D FID represents the selected readout and current 2D window settings. |
| **Export 2D SVG** | The current 2D map as SVG with the axes, colorbar, and layer markers. |
| **Export windowed 1D fid** | A Varian-format 1D `.fid` directory representing the displayed projection. The exporter reconstructs a time-domain signal from the processed curve. |

## Walkthrough with shimmed D-glucose

1. Click **Browse** to select [`glucose_homo_SCALAR_190ms.fid`](raw/glucose/glucose_homo_SCALAR_190ms.fid/), or drag the folder into the GUI. Set **np1 total** to 200, **np2** to 256, **step** to 201, **fn1** to 125, **fn2** to 1024, and **Ta (us)** to 400. Choose **Magnitude**, **+Ga + -Ga**, and **contour**, with **Auto shear and F1 align** enabled. Click **Process**.
2. Open **Advanced processing** and set both polarity offsets to 2. The main window updates to the corrected 2D spectrum.

![EPSI Processor showing the combined-polarity 2D magnitude spectrum of shimmed D-glucose](docs/glucose-homo-2d.png)

3. Enter **First layer** 76 and **Last layer** 82, or drag the two solid red lines to those layers on the 2D map, to select the α-D-glucopyranose network. Select **Sum** and **Uniform**, with **2D F1 window**, **2D F2 window**, and **Projection F2** set to **None**. Inspect the 1D curve in the lower panel. The β-D-glucopyranose projection uses layers 45–52.

![EPSI Advanced Processing showing the selected layers 76–82 and the resulting 1D spectrum](docs/glucose-homo-alpha-projection.png)

## MATLAB entry points

| File | Role |
|---|---|
| [`EPSIProcessorGUI.m`](processing/epsi/EPSIProcessorGUI.m) | Opens the main window and manages the Varian FID input and spectrum preview. |
| [`processEPSIData.m`](processing/epsi/processEPSIData.m) | Segments the echo train, aligns the readouts, and performs the 2D Fourier transform. |
| [`EPSIProjectionGUI.m`](processing/epsi/EPSIProjectionGUI.m) | Provides advanced reconstruction settings, optimization, slice selection, and export. |
| [`applyEPSI2DWindow.m`](processing/epsi/applyEPSI2DWindow.m) and [`computeEPSIProjection.m`](processing/epsi/computeEPSIProjection.m) | Apply 2D apodization and compute the selected-layer 1D projection. |
| [`optimizeEPSIParams.m`](processing/epsi/optimizeEPSIParams.m) and [`optimizeEPSI2DWindow.m`](processing/epsi/optimizeEPSI2DWindow.m) | Evaluate candidate readout settings and apodization windows. |
| [`load_fid.m`](processing/epsi/load_fid.m) and [`writeVarianFID.m`](processing/epsi/writeVarianFID.m) | Read and write Varian-format FIDs. |

## Citation

If you use these data or the processing code, please cite the accompanying SCALAR manuscript named above.
