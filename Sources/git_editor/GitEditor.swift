// The Swift Programming Language
// https://docs.swift.org/swift-book


import Foundation
import Darwin

// MARK: - Git Editor

struct GitEditor {

    var repositoryPath: String

    // MARK: Git Process

    @discardableResult
    func git(
        _ arguments: [String],
        interactive: Bool = false
    ) throws -> Int {

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git", "-C", repositoryPath] + arguments

        if interactive {
            process.standardInput = FileHandle.standardInput
            process.standardOutput = FileHandle.standardOutput
            process.standardError = FileHandle.standardError

            try process.run()
            process.waitUntilExit()
            return Int(process.terminationStatus)
        }

        let output = Pipe()
        let errorOutput = Pipe()

        process.standardOutput = output
        process.standardError = errorOutput

        try process.run()

        let data = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorOutput.fileHandleForReading.readDataToEndOfFile()

        process.waitUntilExit()

        let result = String(decoding: data, as: UTF8.self)
        let error = String(decoding: errorData, as: UTF8.self)

        if !result.isEmpty {
            print(result, terminator: "")
        }

        if process.terminationStatus != 0 && !error.isEmpty {
            print(error, terminator: "")
        }

        return Int(process.terminationStatus)
    }

    // MARK: Menu Helpers

    func prompt(_ message: String) -> String {
        print(message, terminator: " ")
        return readLine()?.trimmingCharacters(
            in: .whitespacesAndNewlines
        ) ?? ""
    }

    func pause() {
        _ = prompt("\nPress Enter to continue...")
    }

    func header(_ title: String) {
        print("\n========================================")
        print("  \(title)")
        print("========================================\n")
    }

    // MARK: Main Menu

    func start() {

        while true {
            header("GIT HISTORY EDITOR")

            print("Project: \(repositoryPath)\n")

            print("""
            1. View Git History
            2. Update Git History
            3. Manage Commit Authors
            4. Remove Co-authors
            5. Repository Information
            0. Exit
            """)

            let choice = prompt("\nSelect an option:")

            switch choice {

            case "1":
                historyMenu()

            case "2":
                updateMenu()

            case "3":
                authorMenu()

            case "4":
                removeCoauthors()

            case "5":
                repositoryInfo()

            case "0":
                print("Goodbye!")
                return

            default:
                print("Invalid option.")
                pause()
            }
        }
    }

    // MARK: History Menu

    func historyMenu() {

        while true {
            header("GIT HISTORY")

            print("""
            1. View recent commits
            2. Search commits by author
            3. Search commits by message
            4. View commit details
            5. List all contributors
            0. Back
            """)

            let choice = prompt("\nSelect:")

            switch choice {

            case "1":
                let count = prompt("Number of commits (default 20):")
                let number = Int(count) ?? 20

                if number > 0 {
                    _ = try? git([
                        "log", "-n", "\(number)",
                        "--format=%h | %an <%ae> | %s"
                    ])
                }

            case "2":
                let author = prompt("Enter author name or email:")
                _ = try? git(["log", "--all", "--author=\(author)",
                              "--format=%h | %an <%ae> | %s"])

            case "3":
                let message = prompt("Enter commit message keyword:")
                _ = try? git(["log", "--all", "--grep=\(message)",
                              "--format=%h | %an | %s"])

            case "4":
                let hash = prompt("Enter commit hash:")
                _ = try? git(["show", "--stat", hash])

            case "5":
                _ = try? git(["shortlog", "-sne", "--all"])

            case "0":
                return

            default:
                print("Invalid option.")
            }

            pause()
        }
    }

    // MARK: Update History Menu

    func updateMenu() {

        while true {
            header("UPDATE GIT HISTORY")

            print("""
            1. Edit latest commit message
            2. Edit older commit message
            3. Change commit author
            4. Change author email
            5. Remove a commit
            6. Squash commits
            7. Reorder commits
            0. Back
            """)

            let choice = prompt("\nSelect:")

            switch choice {

            case "1":
                editLatestCommit()

            case "2":
                editOlderCommit()

            case "3":
                changeAuthor(emailOnly: false)

            case "4":
                changeAuthor(emailOnly: true)

            case "5":
                removeCommit()

            case "6":
                squashCommits()

            case "7":
                reorderCommits()

            case "0":
                return

            default:
                print("Invalid option.")
            }

            pause()
        }
    }

    // MARK: Edit Latest Commit

    func editLatestCommit() {

        header("EDIT LATEST COMMIT")

        _ = try? git(["log", "-1", "--format=%h | %an <%ae>%n%s"])

        let confirm = prompt("Open your default Git editor? (y/n):")

        guard confirm.lowercased() == "y" else {
            return
        }

        print("\nOpening configured Git editor...")

        do {
            let status = try git(
                ["commit", "--amend"],
                interactive: true
            )

            if status == 0 {
                print("\n✓ Commit updated successfully.")
            } else {
                print("\nCommit editing was unsuccessful or cancelled.")
            }
        } catch {
            print("Error: \(error)")
        }
    }

    // MARK: Edit Older Commit

    func editOlderCommit() {

        header("EDIT OLDER COMMIT")

        _ = try? git([
            "log", "-10",
            "--format=%h | %an | %s"
        ])

        guard let count = Int(prompt(
            "How many recent commits should be included in rebase?"
        )), count > 0 else {
            print("Invalid number.")
            return
        }

        print("\nOpening interactive rebase editor...")

        do {
            let status = try git(
                ["rebase", "-i", "HEAD~\(count)"],
                interactive: true
            )

            if status == 0 {
                print("✓ Rebase completed.")
            } else {
                print("Rebase stopped. Check Git's instructions.")
            }
        } catch {
            print("Error: \(error)")
        }
    }

    // MARK: Change Author

    func changeAuthor(emailOnly: Bool) {

        header(emailOnly ? "CHANGE AUTHOR EMAIL" : "CHANGE COMMIT AUTHOR")

        _ = try? git(["log", "-1", "--format=%h | %an <%ae>"])

        let name: String

        if emailOnly {
            name = ""
        } else {
            name = prompt("New author name:")
        }

        let email = prompt("New author email:")

        guard !email.isEmpty,
              email.contains("@") else {
            print("Please enter a valid email.")
            return
        }

        let author = emailOnly
            ? email
            : "\(name) <\(email)>"

        let confirm = prompt("Apply to latest commit? (y/n):")

        guard confirm.lowercased() == "y" else {
            return
        }

        do {
            let status = try git([
                "commit", "--amend",
                "--author=\(author)",
                "--no-edit"
            ])

            if status == 0 {
                print("✓ Author updated.")
            }
        } catch {
            print("Error: \(error)")
        }
    }

    // MARK: Remove Commit

    func removeCommit() {

        header("REMOVE COMMIT")

        _ = try? git(["log", "-10", "--oneline"])

        print("""
        
        This operation rewrites history.
        For older commits, use interactive rebase and change
        the selected commit's 'pick' to 'drop'.

        """)

        let count = prompt("Rebase the last how many commits?")

        guard let number = Int(count), number > 0 else {
            print("Invalid number.")
            return
        }

        if prompt("Continue? (y/n):").lowercased() == "y" {
            _ = try? git(
                ["rebase", "-i", "HEAD~\(number)"],
                interactive: true
            )
        }
    }

    // MARK: Squash Commits

    func squashCommits() {

        header("SQUASH COMMITS")

        let count = prompt("Number of recent commits to combine:")

        guard let number = Int(count), number > 1 else {
            print("Enter a number greater than 1.")
            return
        }

        print("""
        
        The interactive editor will open.
        Change subsequent 'pick' entries to 'squash'
        or 'fixup' to combine commits.

        """)

        if prompt("Continue? (y/n):").lowercased() == "y" {
            _ = try? git(
                ["rebase", "-i", "HEAD~\(number)"],
                interactive: true
            )
        }
    }

    // MARK: Reorder Commits

    func reorderCommits() {

        header("REORDER COMMITS")

        let count = prompt("Number of recent commits:")

        guard let number = Int(count), number > 1 else {
            print("Enter a number greater than 1.")
            return
        }

        print("Reorder the 'pick' entries in the editor.")

        _ = try? git(
            ["rebase", "-i", "HEAD~\(number)"],
            interactive: true
        )
    }

    // MARK: Author Menu

    func authorMenu() {

        header("COMMIT AUTHORS")

        print("""
        1. List all authors
        2. Show author commit counts
        3. Show author emails
        0. Back
        """)

        let choice = prompt("\nSelect:")

        switch choice {

        case "1", "2", "3":
            _ = try? git(["shortlog", "-sne", "--all"])

        case "0":
            return

        default:
            print("Invalid option.")
        }

        pause()
    }

    // MARK: Remove Co-authors

    func removeCoauthors() {

        header("REMOVE CO-AUTHORS")

        print("""
        This rewrites commit messages across repository history.

        Make a backup before continuing.
        Install git-filter-repo if necessary.

        """)

        let confirm = prompt("Continue? (yes/no):")

        guard confirm.lowercased() == "yes" else {
            return
        }

        let callback = """
        return b"\\n".join(
            line for line in message.split(b"\\n")
            if not line.lower().startswith(b"co-authored-by:")
        )
        """

        do {
            let status = try git([
                "filter-repo",
                "--message-callback",
                callback
            ], interactive: true)

            if status == 0 {
                print("✓ History cleanup completed.")
            }
        } catch {
            print("Error: \(error)")
        }
    }

    // MARK: Repository Information

    func repositoryInfo() {

        header("REPOSITORY INFORMATION")

        _ = try? git(["rev-parse", "--show-toplevel"])
        _ = try? git(["branch", "--show-current"])
        _ = try? git(["status", "--short", "--branch"])
        _ = try? git(["remote", "-v"])

        pause()
    }
}

// MARK: - Application Entry Point

@main
struct GitEditorApp {

    static func main() {

        let arguments = Array(CommandLine.arguments.dropFirst())

        var path = arguments.first ?? FileManager.default.currentDirectoryPath

        path = (path as NSString).expandingTildeInPath

        var isDirectory: ObjCBool = false

        guard FileManager.default.fileExists(
            atPath: path,
            isDirectory: &isDirectory
        ), isDirectory.boolValue else {
            print("✗ Folder does not exist: \(path)")
            exit(EXIT_FAILURE)
        }

        // Verify Git repository
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [
            "git", "-C", path,
            "rev-parse", "--show-toplevel"
        ]

        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()

            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()

            guard process.terminationStatus == 0 else {
                print("✗ No Git repository found.")
                print("\nOpen a Git project or provide a folder:")
                print("git_editor /path/to/repository")
                exit(EXIT_FAILURE)
            }

            let root = String(
                decoding: data,
                as: UTF8.self
            ).trimmingCharacters(in: .whitespacesAndNewlines)

            print("\n✓ Git repository detected: \(root)")

            GitEditor(repositoryPath: root).start()

        } catch {
            print("Error: \(error)")
            exit(EXIT_FAILURE)
        }
    }
}
