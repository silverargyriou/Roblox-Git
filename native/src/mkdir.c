#include <windows.h>
#include <stdio.h>

int ensure_dir(const char* dir_path) {
    if (dir_path == NULL || dir_path[0] == '\0') {
        return -1;
    }

    if (CreateDirectoryA(dir_path, NULL)) {
        return 0; // Created
    }

    DWORD err = GetLastError();
    if (err == ERROR_ALREADY_EXISTS) {
        return 0; // Already exists
    }

    fprintf(stderr, "mkdir failed (WinErr=%lu): %s\n", err, dir_path);
    return -1;
}

int main(int argc, char** argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: mkdir.exe <folder_path>\n");
        return 1;
    }
    return ensure_dir(argv[1]) == 0 ? 0 : 1;
}
