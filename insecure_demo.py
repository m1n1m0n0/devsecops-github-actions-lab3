import subprocess


def list_files(user_input):
    subprocess.run(
        ["ls", user_input],
        shell=False,
        check=True
    )
