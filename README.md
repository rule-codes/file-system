# file-system

Use this package when your code reads, writes, lists, copies, moves or deletes files and directories, and you want writes that can't leave a half-written file and errors you can switch over.

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/file-system", branch: "main")`
- `.product(name: "File System", package: "file-system")`
- `.product(name: "File System Interface", package: "file-system")`
- `.product(name: "File System Test Support", package: "file-system")`
- `.product(name: "File System Foundation Integration", package: "file-system")`

## Products

- `File System` (library)
- `File System Interface` (library)
- `File System Test Support` (library)
- `File System Foundation Integration` (library)

## Traits

- `Watch`
- `Threads`
- `Glob`
- `IO`
- `Interface`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### File_System

- `File.Copy` (struct)
- `File.Create` (struct)
- `File.Delete` (struct)
- `File.Descriptor` (struct)
- `File.Descriptor.Open` (struct)
- `File.Descriptor.Open.Error` (enum)
- `File.Directory` (struct)
- `File.Directory.Contents` (enum)
- `File.Directory.Contents.Control` (enum)
- `File.Directory.Contents.Error` (enum)
- `File.Directory.Contents.Iterator` (struct)
- `File.Directory.Contents.Iterator.Handle` (class)
- `File.Directory.Copy` (struct)
- `File.Directory.Create` (struct)
- `File.Directory.Delete` (struct)
- `File.Directory.Directories` (struct)
- `File.Directory.Entries` (struct)
- `File.Directory.Entry` (struct)
- `File.Directory.Entry.Kind` (enum)
- `File.Directory.Files` (struct)
- `File.Directory.Glob` (struct)
- `File.Directory.Glob.Match` (struct)
- `File.Directory.Iterator` (struct)
- `File.Directory.Iterator.Error` (enum)
- `File.Directory.Move` (struct)
- `File.Directory.Stat` (struct)
- `File.Directory.Walk` (struct)
- `File.Directory.Walk.Control` (enum)
- `File.Directory.Walk.Error` (enum)
- `File.Directory.Walk.Options` (struct)
- `File.Directory.Walk.Undecodable` (enum)
- `File.Directory.Walk.Undecodable.Context` (struct)
- `File.Directory.Walk.Undecodable.Policy` (enum)
- `File.Handle` (struct)
- `File.Handle.Error` (enum)
- `File.Handle.Open` (struct)
- `File.Handle.Open.Error` (enum)
- `File.Link` (struct)
- `File.Link.Target` (struct)
- `File.Move` (struct)
- `File.Name` (struct)
- `File.Name.Decode` (enum)
- `File.Name.Decode.Error` (struct)
- `File.Open` (struct)
- `File.Open.Error` (typealias)
- `File.Read` (struct)
- `File.Stat` (struct)
- `File.System` (enum)
- `File.System.Canonical` (enum)
- `File.System.Canonical.Error` (enum)
- `File.System.Copy` (enum)
- `File.System.Copy.Error` (typealias)
- `File.System.Copy.Options` (typealias)
- `File.System.Create` (enum)
- `File.System.Create.Directory` (enum)
- `File.System.Create.Directory.Error` (enum)
- `File.System.Create.Directory.Options` (struct)
- `File.System.Create.Options` (struct)
- `File.System.Delete` (enum)
- `File.System.Delete.Contents` (enum)
- `File.System.Delete.Error` (enum)
- `File.System.Delete.Options` (struct)
- `File.System.Error` (enum)
- `File.System.IO` (enum)
- `File.System.IO.Capabilities` (struct)
- `File.System.IO.Error` (enum)
- `File.System.Intermediates` (enum)
- `File.System.Link` (enum)
- `File.System.Link.Hard` (enum)
- `File.System.Link.Hard.Error` (enum)
- `File.System.Link.Read` (enum)
- `File.System.Link.Read.Target` (enum)
- `File.System.Link.Read.Target.Error` (enum)
- `File.System.Link.Resolution` (enum)
- `File.System.Link.Symbolic` (enum)
- `File.System.Link.Symbolic.Error` (enum)
- `File.System.Metadata` (enum)
- `File.System.Metadata.Attributes` (enum)
- `File.System.Metadata.Attributes.Error` (typealias)
- `File.System.Metadata.Info` (struct)
- `File.System.Metadata.Info.Times` (struct)
- `File.System.Metadata.Kind` (enum)
- `File.System.Metadata.Ownership` (struct)
- `File.System.Metadata.Ownership.Error` (enum)
- `File.System.Metadata.Permissions` (struct)
- `File.System.Metadata.Permissions.Class` (struct)
- `File.System.Metadata.Permissions.Default` (struct)
- `File.System.Metadata.Permissions.Error` (enum)
- `File.System.Move` (enum)
- `File.System.Move.Error` (enum)
- `File.System.Move.Options` (struct)
- `File.System.Parent` (enum)
- `File.System.Parent.Check` (enum)
- `File.System.Parent.Check.Error` (enum)
- `File.System.Parent.Check.Operation` (enum)
- `File.System.Read` (enum)
- `File.System.Read.Full` (enum)
- `File.System.Read.Full.Error` (enum)
- `File.System.Read.Range` (enum)
- `File.System.Read.Range.Error` (enum)
- `File.System.Stat` (enum)
- `File.System.Trash` (enum)
- `File.System.Trash.Error` (enum)
- `File.System.Write` (enum)
- `File.System.Write.Append` (enum)
- `File.System.Write.Append.Error` (enum)
- `File.System.Write.Atomic` (enum)
- `File.System.Write.Atomic.Commit` (enum)
- `File.System.Write.Atomic.Commit.Phase` (enum)
- `File.System.Write.Atomic.Error` (enum)
- `File.System.Write.Atomic.Options` (struct)
- `File.System.Write.Atomic.Ownership` (enum)
- `File.System.Write.Atomic.Preservation` (struct)
- `File.System.Write.Atomic.Strategy` (enum)
- `File.System.Write.Durability` (enum)
- `File.System.Write.Streaming` (enum)
- `File.System.Write.Streaming.Atomic` (enum)
- `File.System.Write.Streaming.Atomic.Options` (struct)
- `File.System.Write.Streaming.Atomic.Strategy` (enum)
- `File.System.Write.Streaming.Commit` (enum)
- `File.System.Write.Streaming.Commit.Policy` (enum)
- `File.System.Write.Streaming.Context` (struct)
- `File.System.Write.Streaming.Context.Destination` (struct)
- `File.System.Write.Streaming.Direct` (enum)
- `File.System.Write.Streaming.Direct.Options` (struct)
- `File.System.Write.Streaming.Direct.Strategy` (enum)
- `File.System.Write.Streaming.Error` (enum)
- `File.System.Write.Streaming.Options` (struct)
- `File.Write` (struct)
- `Path.Application` (enum)
- `Path.Property` (struct)
- `Path.Temporary` (enum)
- `Path.Temporary.Error` (enum)

### File_System_Interface

- `File.System.Reading` (struct)
- `File.System.Reading.Interface` (protocol)
- `File.System.Writing` (struct)
- `File.System.Writing.Interface` (protocol)

### File_System_Test_Support

- `File.Directory.Temporary` (enum)
- `File.Directory.Temporary.Error` (enum)
- `File.Directory.Temporary.Scope` (struct)
- `File.Temporary` (struct)
- `Test` (enum)
- `Test.Delay` (enum)
- `Test.Glob` (enum)
- `Test.Glob.Fixture` (enum)
- `Test.Glob.Fixture.Error` (enum)
- `Test.Retry` (enum)

## Operations

### `File.System.Reading`

- `exists(at:)`
- `info(at:links:)`
- `bytes(at:)`
- `list(at:)`

### `File.System.Writing`

- `write(_:to:intermediates:options:)`
- `delete(at:contents:)`
- `copy(from:to:options:)`
- `move(from:to:options:)`
