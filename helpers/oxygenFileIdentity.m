function identity=oxygenFileIdentity(path)
% Follow links and preserve the filesystem timestamp's available precision.
file=java.io.File(char(path)).getCanonicalFile();
assert(file.isFile(),'OxygenDynamics:MissingSource','Cannot read source file: %s',path);
timestamp=java.nio.file.Files.getLastModifiedTime(file.toPath(),javaArray('java.nio.file.LinkOption',0));
identity=struct('Path',char(file.getPath()),'Bytes',double(file.length()),'Modified',char(timestamp.toString()));
end
