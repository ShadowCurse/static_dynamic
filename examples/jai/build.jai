// All examles use same build.jai, so put it here to be re-used.
// Compiles `<source>.jai` into `<build path>/<source name>.o`:
// jai build.jai - <absolute source path> <absolute build path>
// The paths have to be absolute, since the compiler changes the working directory to this file's one.
#run {
    set_build_options_dc(.{do_output = false});
    arguments := get_build_options().compile_time_command_line;
    name := path_basename(arguments[0]);

    w := compiler_create_workspace(name);
    options := get_build_options(w);
    options.output_type = .OBJECT_FILE;
    options.output_executable_name = name;
    options.output_path = arguments[1];
    options.intermediate_path = arguments[1];
    options.runtime_support_definitions = .ONLY_INIT;
    options.text_output_flags = 0;
    set_build_options(options, w);
    add_build_file(arguments[0], w);
}

#import "Basic";
#import "Compiler";
#import "String";
