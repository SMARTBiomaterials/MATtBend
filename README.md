# MATtBend

A MATLAB tool for tracking beam tip deflection in video files. MATtBend uses point tracking to measure absolute deflection and X/Y displacement components over time, outputting results as Excel spreadsheets and plots.

## Features

- Batch processing of multiple video files (`.mp4`, `.avi`, `.mov`, `.mkv`, `.wmv`, `.m4v`)
- Interactive scale calibration (draw a scale bar) or manual mm/pixel entry
- Single-point tip tracking using minimum eigenvalue feature detection
- Outputs per-video and combined master Excel files
- Generates deflection and displacement plots
- Saves overlay images of initial and final tracked points

## Requirements

- MATLAB R2020a or later
- [Computer Vision Toolbox](https://www.mathworks.com/products/computer-vision.html)
- [Image Processing Toolbox](https://www.mathworks.com/products/image-processing.html)

## Usage

Two versions are provided:

### GUI Version (recommended)
Run `MATtBend_gui.m` in MATLAB. A window will appear where you can:
- Browse for your video folder
- Choose the scale method and enter mm/pixel if needed
- Set frames to skip and frame interval
- Click **Run Analysis** and monitor progress in the status log

### Command-Line Version
1. Run `MATtBend.m` in MATLAB
2. Select the folder containing your `.mp4` video files
3. Choose the scale definition method:
   - **Draw scale bar**: interactively draw a line on the first frame of each video and enter its known length
   - **Enter mm/pixel manually**: type a single mm/pixel value applied to all videos
4. Draw a rectangle around the beam tip on each video's first frame
5. The script processes all videos and saves results to the video folder

### Compiling to a Standalone Executable
If you have the [MATLAB Compiler](https://www.mathworks.com/products/compiler.html), you can create a standalone `.exe` that runs without a MATLAB license (users only need the free MATLAB Runtime):
```matlab
mcc -m MATtBend_gui.m
```

## Output

For each video:
- `<video_name>.xlsx` — time-series data with absolute deflection, X and Y displacement (in mm)
- `video_<n>_initial_tracked_points.png` — overlay of detected feature points on the first frame
- `video_<n>_final_tracked_points.png` — overlay of tracked points on the last frame

Combined:
- `Master_Analysis_<date>.xlsx` — all videos side-by-side with a shared time column

## Coordinate Convention

| Direction | Sign |
|-----------|------|
| Rightward | +X   |
| Upward    | +Y   |

Note: image coordinates have Y increasing downward, so the script flips the Y sign.

## Examples

See the [`examples/`](examples/) folder for sample output plots and tracked point overlays.

## Citation

If you use MATtBend in academic work, please cite:

```bibtex
@article{burgess2025ionomeric,
  title={Ionomeric extracellular matrices for dynamic soft robotic tissue engineering devices through protein sulfonation},
  author={Burgess, Matthew K and Murray, Ryan T and Lucian, Veronica M and Liu, Zekun and Cleveland, Robin O and Beeston, Callum J and Nair, Malavika},
  journal={arXiv preprint arXiv:2504.05302},
  year={2025}
}
```

## License

This work is licensed under a [Creative Commons Attribution 4.0 International License](LICENSE).

## Authors

Matthew K. Burgess, Ryan T. Murray & Malavika Nair

SMART Biomaterials Research Group, University of Oxford, United Kingdom
