
import Foundation

enum GitHistoryError: Error {
    case commandFailed(String)
    case invalidArguments
}

func git(_ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["git"] + arguments

    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.standardError

    try process.run()
    process.waitUntilExit()

    let data = output.fileHandleForReading.readDataToEndOfFile()

    if !data.isEmpty {
        print(
            String(decoding: data, as: UTF8.self),
            terminator: ""
        )
    }

    guard process.terminationStatus == 0 else {
        throw GitHistoryError.commandFailed(
            "Git exited with status \(process.terminationStatus)"
        )
    }
}

func usage() {
    print("""
    Git History Editor

    Usage:
      git_editor authors
      git_editor log
      git_editor amend <message>
      git_editor rebase <number>
      git_editor remove-coauthors [--apply]

    Commands:
      authors          List all commit authors
      log              Show commit history
      amend            Change latest commit message
      rebase           Interactive rebase
      remove-coauthors Remove co-author lines

    """)
}

func mainCommand() throws {
    let args = Array(CommandLine.arguments.dropFirst())

    guard let command = args.first else {
        usage()
        return
    }

    switch command {

    case "authors":
        try git(["shortlog", "-sne", "--all"])

    case "log":
        try git([
            "log",
            "--all",
            "--pretty=format:%h | %an <%ae> | %s"
        ])
        print("")

    case "amend":
        guard args.count >= 2 else {
            throw GitHistoryError.invalidArguments
        }

        let message = args.dropFirst().joined(separator: " ")
        try git(["commit", "--amend", "-m", message])

    case "rebase":
        guard args.count == 2,
              let count = Int(args[1]),
              count > 0 else {
            throw GitHistoryError.invalidArguments
        }

        try git(["rebase", "-i", "HEAD~\(count)"])

    case "remove-coauthors":
        let apply = args.contains("--apply")

        guard apply else {
            print("""
            Preview: Remove Co-authored-by lines from Git history.

            Apply with:
              git_editor remove-coauthors --apply
            """)
            return
        }

        let callback = """
        return b"\\n".join(
            line for line in message.split(b"\\n")
            if not line.lower().startswith(b"co-authored-by:")
        )
        """

        try git([
            "filter-repo",
            "--message-callback",
            callback
        ])

        print("Co-author lines removed successfully.")

    case "help", "--help", "-h":
        usage()

    default:
        usage()
        throw GitHistoryError.invalidArguments
    }
}
