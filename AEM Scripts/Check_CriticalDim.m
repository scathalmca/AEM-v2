function [Conversion, Project] = Check_CriticalDim(Project, critical_dim)
%CHECK_CRITICALDIM Convert project geometry to the units required by the
%specified critical dimension.
%
%   [Conversion, Project] = Check_CriticalDim(Project, critical_dim)
%
%   critical_dim is supplied in microns.
%   If critical_dim is an integer >= 1, the project is converted to UM.
%   Otherwise, the project is converted to NM.
%
%   Conversion is the factor applied to all physical lengths and
%   coordinates outside this function:
%       NM -> UM : 0.001
%       UM -> UM : 1
%       UM -> NM : 1000
%       NM -> NM : 1

    % Validate critical dimension
    if ~isnumeric(critical_dim) || ~isscalar(critical_dim) || ...
            ~isfinite(critical_dim) || critical_dim <= 0
        error('Check_CriticalDim:InvalidCriticalDimension', ...
            'critical_dim must be a positive, finite numeric scalar in microns.');
    end

    % Read original units and box dimensions
    length_unit = upper(string(Project.DimensionBlock.LengthUnit));
    xBoxSize = Project.GeometryBlock.xBoxSize;
    yBoxSize = Project.GeometryBlock.yBoxSize;

    % Decide target units and conversion factor.
    % critical_dim is assumed to be supplied in microns.
    if critical_dim >= 1 && mod(critical_dim, 1) == 0
        target_unit = "UM";
        target_critical_dim = critical_dim;
    else
        target_unit = "NM";
        target_critical_dim = critical_dim * 1000;
    end

    % Determine the factor required to convert the project geometry.
    if length_unit == target_unit
        Conversion = 1;
    elseif length_unit == "NM" && target_unit == "UM"
        Conversion = 0.001;
    elseif length_unit == "UM" && target_unit == "NM"
        Conversion = 1000;
    else
        error('Check_CriticalDim:UnsupportedLengthUnit', ...
            'Unsupported project length unit: %s. Expected UM or NM.', length_unit);
    end

    % Convert box dimensions. Keep local dimensions in the target units
    % for the cell-count calculation below.
    xBoxSize = xBoxSize * Conversion;
    yBoxSize = yBoxSize * Conversion;
    Project.GeometryBlock.changeBoxSizeXY(xBoxSize, yBoxSize);

    % Convert every polygon coordinate, including negative values and
    % values between -1 and 1. Do not apply a coordinate threshold.
    polygons = Project.GeometryBlock.ArrayOfPolygons;
    for i = 1:numel(polygons)
        XCoords = polygons{1,i}.XCoordinateValues;
        YCoords = polygons{1,i}.YCoordinateValues;

        XCoords = cellfun(@(x) x .* Conversion, XCoords, ...
            'UniformOutput', false);
        YCoords = cellfun(@(y) y .* Conversion, YCoords, ...
            'UniformOutput', false);

        Project.GeometryBlock.ArrayOfPolygons{1,i}.XCoordinateValues = XCoords;
        Project.GeometryBlock.ArrayOfPolygons{1,i}.YCoordinateValues = YCoords;
    end

    % Convert the thickness of every dielectric layer.
    % Dielectric thicknesses are physical lengths, so they must use the
    % same conversion factor as the box dimensions and polygon coordinates.
    dielectricLayers = Project.GeometryBlock.SonnetBox.ArrayOfDielectricLayers;
    for i = 1:numel(dielectricLayers)
        Project.GeometryBlock.SonnetBox.ArrayOfDielectricLayers{1,i}.Thickness = ...
            Project.GeometryBlock.SonnetBox.ArrayOfDielectricLayers{1,i}.Thickness * Conversion;
    end

    % Update project units
    Project.DimensionBlock.LengthUnit = target_unit;

    % Set the number and size of cells using the converted dimensions.
    Project.changeNumberOfCells( ...
        xBoxSize / target_critical_dim, ...
        yBoxSize / target_critical_dim);
    Project.changeCellSizeUsingNumberOfCellsXY( ...
        target_critical_dim, target_critical_dim);

    % Set origin: X = 0, Y = maximum box height
    Project.GeometryBlock.LocalOrigin.X = 0;
    Project.GeometryBlock.LocalOrigin.Y = Project.GeometryBlock.yBoxSize;

    % Save project
    Project.save();
end
